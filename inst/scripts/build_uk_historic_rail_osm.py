#!/usr/bin/env python3
"""
Build uk_historic_rail_osm.gpkg from OpenStreetMap PBF extracts (Great Britain
and Northern Ireland) using DuckDB ST_ReadOSM() + spatial joins, promoting all
relevant OSM tags as typed columns and auditing active-railway start/end dates.

Usage:
  python3 inst/scripts/build_uk_historic_rail_osm.py \
    --gb-pbf /data/bronze/geofabrik/great-britain/great-britain-261025.osm.pbf \
    --ni-pbf /data/bronze/geofabrik/ireland-and-northern-ireland/ireland-and-northern-ireland-latest.osm.pbf \
    --countries /data/bronze/ons/countries-dec-2024-buc/CTRY_DEC_2024_UK_BUC.geojson \
    --out /data/silver/uktransit/publication/uk_historic_rail_osm.gpkg
"""

import argparse
import csv
import os
import re
import subprocess
import tempfile
from pathlib import Path

DUCKDB_BIN = os.environ.get("DUCKDB_BIN", "/home/rbn/bin/duckdb")
TMP_ROOT = Path(os.environ.get("TMPDIR", "/mnt/secondary/tmp/duckdb_hist_rail"))

MONTHS = {
    "january": 1, "jan": 1,
    "february": 2, "feb": 2,
    "march": 3, "mar": 3,
    "april": 4, "apr": 4,
    "may": 5,
    "june": 6, "jun": 6,
    "july": 7, "jul": 7,
    "august": 8, "aug": 8,
    "september": 9, "sep": 9, "sept": 9,
    "october": 10, "oct": 10,
    "november": 11, "nov": 11,
    "december": 12, "dec": 12,
}

NON_TRACK_TYPES = (
    "platform", "station", "halt", "signal_box", "turntable",
    "ventilation_shaft", "engine_shed", "depot", "workshop",
    "crossing", "level_crossing", "buffer_stop", "milestone",
    "yard", "wash", "gantry", "switch", "traverser",
    "roundhouse", "platform_edge", "water_tower", "crane",
    "stop", "tram_stop", "subway_entrance", "site",
    "proposed", "construction",
)


def parse_osm_date(raw):
    """Return (year: int|None, precision: str, norm: str|None, is_accurate: bool)."""
    if not raw:
        return None, "missing", None, False
    s = raw.strip()
    if not s:
        return None, "missing", None, False

    # Approximate / uncertain / open-ended markers
    if re.search(r"^(~|c\.|ca\.|circa|before|after|early|mid|late|<|>)|\?|s$|/|\.\.", s, re.I):
        m = re.search(r"(1[789]\d{2}|20[0-2]\d)", s)
        yr = int(m.group(1)) if m else None
        return yr, "approx", s, False

    # Exact ISO YYYY-MM-DD
    m = re.fullmatch(r"(\d{4})-(\d{2})-(\d{2})", s)
    if m:
        y, mo, d = int(m.group(1)), int(m.group(2)), int(m.group(3))
        if 1750 <= y <= 2026 and 1 <= mo <= 12 and 1 <= d <= 31:
            return y, "day", f"{y:04d}-{mo:02d}-{d:02d}", True
        return None, "invalid", s, False

    # Missing second hyphen typo e.g. 1969-0815
    m = re.fullmatch(r"(\d{4})-(\d{2})(\d{2})", s)
    if m:
        y, mo, d = int(m.group(1)), int(m.group(2)), int(m.group(3))
        if 1750 <= y <= 2026 and 1 <= mo <= 12 and 1 <= d <= 31:
            return y, "day", f"{y:04d}-{mo:02d}-{d:02d}", True
        return None, "invalid", s, False

    # ISO YYYY-MM
    m = re.fullmatch(r"(\d{4})-(\d{2})", s)
    if m:
        y, mo = int(m.group(1)), int(m.group(2))
        if 1750 <= y <= 2026 and 1 <= mo <= 12:
            return y, "month", f"{y:04d}-{mo:02d}", True
        return None, "invalid", s, False

    # ISO YYYY
    m = re.fullmatch(r"(\d{4})", s)
    if m:
        y = int(m.group(1))
        if 1750 <= y <= 2026:
            return y, "year", f"{y:04d}", True
        return None, "invalid", s, False

    # Text "2 June 1845" / "17 July 1981"
    m = re.fullmatch(r"(\d{1,2})\s+([A-Za-z]+)\s+(\d{4})", s)
    if m and m.group(2).lower() in MONTHS:
        d, mo, y = int(m.group(1)), MONTHS[m.group(2).lower()], int(m.group(3))
        if 1750 <= y <= 2026 and 1 <= d <= 31:
            return y, "day", f"{y:04d}-{mo:02d}-{d:02d}", True
        return None, "invalid", s, False

    # Text "May 2013" / "April 2009"
    m = re.fullmatch(r"([A-Za-z]+)\s+(\d{4})", s)
    if m and m.group(1).lower() in MONTHS:
        mo, y = MONTHS[m.group(1).lower()], int(m.group(2))
        if 1750 <= y <= 2026:
            return y, "month", f"{y:04d}-{mo:02d}", True
        return None, "invalid", s, False

    return None, "invalid", s, False


def classify_dates(row):
    """Evaluate active-railway accuracy for a single extracted way row."""
    sdr = (row.get("start_date_railway") or "").strip()
    sd = (row.get("start_date") or "").strip()
    od = (row.get("opening_date") or "").strip()
    opened = (row.get("opened") or "").strip()
    yoc = (row.get("year_of_construction") or "").strip()

    edr = (row.get("end_date_railway") or "").strip()
    ed = (row.get("end_date") or "").strip()
    closed = (row.get("closed") or "").strip()
    closed_d = (row.get("closed_date") or "").strip()

    start_raw = sdr or sd or od or opened or yoc or None
    end_raw = edr or ed or closed or closed_d or None

    sy, sp, snorm, s_parsed_ok = parse_osm_date(start_raw)
    ey, ep, enorm, e_parsed_ok = parse_osm_date(end_raw)

    hwy = (row.get("highway") or "").strip()
    pres = (row.get("railway_preserved") or "").strip()
    lifecycle = (row.get("lifecycle_status") or "").strip()
    name = (row.get("name") or "").strip()
    sd_is_rail_scoped = bool(sdr)
    ed_is_rail_scoped = bool(edr)

    flags = []
    s_acc = s_parsed_ok
    e_acc = e_parsed_ok

    # 1. Highway overlay post-1970 without explicit :railway scope (cycleway/path opening)
    if s_acc and hwy and not sd_is_rail_scoped and sy is not None and sy >= 1970:
        s_acc = False
        flags.append("highway_overlay_modern_start")

    # 2. Preserved railway with post-1960 start_date (without :railway scope)
    #    reflects heritage reopening rather than original active-railway start
    #    (unless it has an explicit start_date:railway, e.g. new heritage spurs)
    if s_acc and pres == "yes" and not sd_is_rail_scoped and sy is not None and sy >= 1960:
        s_acc = False
        flags.append("heritage_reopening_in_start_date")

    # 3. Inverted interval (end < start)
    if sy is not None and ey is not None and ey < sy:
        if "heritage_reopening_in_start_date" not in flags:
            s_acc = False
            e_acc = False
            flags.append("inverted_end_before_start")

    # 3. Temporary non-historic film/stunt set (e.g. Mission Impossible 7)
    if "stunt" in name.lower() or (sy is not None and sy >= 2015 and lifecycle == "razed" and ey == sy):
        s_acc = False
        e_acc = False
        flags.append("non_railway_temporary_structure")

    # 4. End date on active preserved rail without end_date:railway can still be historic closure
    #    (already handled cleanly above; e_acc stays True unless inverted/invalid)
    if start_raw and not s_parsed_ok:
        flags.append(f"start_{sp}")
    if end_raw and not e_parsed_ok:
        flags.append(f"end_{ep}")

    if s_acc and e_acc:
        flag = "accurate_active_interval"
    elif s_acc and not end_raw:
        flag = "accurate_start_only"
    elif e_acc and not start_raw:
        flag = "accurate_end_only"
    elif s_acc or e_acc:
        flag = ";".join(flags) if flags else "partial_accurate"
    elif start_raw or end_raw:
        flag = ";".join(flags) if flags else "inaccurate_or_unparseable"
    else:
        flag = "no_date_tags"

    return {
        "osm_id": row["osm_id"],
        "rail_start_raw": start_raw or "",
        "rail_end_raw": end_raw or "",
        "rail_start_norm": snorm or "",
        "rail_end_norm": enorm or "",
        "rail_start_year": "" if sy is None else str(sy),
        "rail_end_year": "" if ey is None else str(ey),
        "rail_start_precision": sp,
        "rail_end_precision": ep,
        "date_attribution_flag": flag,
        "has_accurate_rail_start": "1" if s_acc else "0",
        "has_accurate_rail_end": "1" if e_acc else "0",
        "has_accurate_rail_interval": "1" if (s_acc and e_acc) else "0",
    }


def run_duckdb(sql_text):
    with tempfile.NamedTemporaryFile("w", suffix=".sql", delete=False) as tf:
        tf.write(sql_text)
        sql_path = tf.name
    try:
        cmd = [DUCKDB_BIN, "-dark-mode", "-bail", "-batch", "-noheader", "-list"]
        with open(sql_path, "r") as f:
            res = subprocess.run(cmd, stdin=f, capture_output=True, text=True)
        if res.returncode != 0:
            raise RuntimeError(f"DuckDB failed:\n{res.stderr}\n{res.stdout}")
        return res.stdout
    finally:
        os.unlink(sql_path)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--gb-pbf", required=True)
    parser.add_argument("--ni-pbf", default="")
    parser.add_argument("--countries", required=True)
    parser.add_argument("--out", required=True)
    args = parser.parse_args()

    TMP_ROOT.mkdir(parents=True, exist_ok=True)
    out_path = Path(args.out)
    out_path.parent.mkdir(parents=True, exist_ok=True)

    non_track_sql = ", ".join(f"'{v}'" for v in NON_TRACK_TYPES)

    def extract_pbf_sql(pbf_path, label, tbl_prefix):
        return f"""
        CREATE TEMP TABLE {tbl_prefix}_raw_ways AS
        SELECT
          id AS osm_id,
          '{label}' AS extract_region,
          tags,
          refs
        FROM ST_ReadOSM('{pbf_path}')
        WHERE kind = 'way'
          AND len(refs) >= 2
          AND (
            tags['railway'] IN ('abandoned', 'disused', 'razed', 'dismantled', 'historic', 'preserved')
            OR map_contains(tags, 'abandoned:railway')
            OR map_contains(tags, 'disused:railway')
            OR map_contains(tags, 'razed:railway')
            OR map_contains(tags, 'dismantled:railway')
            OR map_contains(tags, 'demolished:railway')
            OR map_contains(tags, 'removed:railway')
            OR map_contains(tags, 'was:railway')
            OR map_contains(tags, 'historic:railway')
            OR tags['railway:preserved'] = 'yes'
            OR tags['historic'] = 'railway'
          )
          AND tags['building'] IS NULL
          AND coalesce(tags['area'], 'no') <> 'yes'
          AND tags['landuse'] IS NULL
          AND coalesce(
            nullif(tags['abandoned:railway'], ''),
            nullif(tags['disused:railway'], ''),
            nullif(tags['razed:railway'], ''),
            nullif(tags['dismantled:railway'], ''),
            nullif(tags['demolished:railway'], ''),
            nullif(tags['removed:railway'], ''),
            nullif(tags['was:railway'], ''),
            nullif(tags['historic:railway'], ''),
            CASE WHEN tags['railway'] NOT IN ('abandoned','disused','razed','dismantled','historic','preserved') THEN tags['railway'] ELSE NULL END,
            ''
          ) NOT IN ({non_track_sql});

        CREATE TEMP TABLE {tbl_prefix}_needed_nodes AS
        SELECT DISTINCT unnest(refs) AS node_id
        FROM {tbl_prefix}_raw_ways;

        CREATE TEMP TABLE {tbl_prefix}_nodes AS
        SELECT p.id AS node_id, p.lon, p.lat
        FROM ST_ReadOSM('{pbf_path}') p
        INNER JOIN {tbl_prefix}_needed_nodes nn ON p.id = nn.node_id
        WHERE p.kind = 'node' AND p.lon IS NOT NULL AND p.lat IS NOT NULL;

        CREATE TEMP TABLE {tbl_prefix}_way_refs AS
        SELECT
          w.osm_id,
          unnest(w.refs) AS node_id,
          unnest(range(1, len(w.refs) + 1)) AS pos
        FROM {tbl_prefix}_raw_ways w;

        CREATE TEMP TABLE {tbl_prefix}_way_pts AS
        SELECT
          rp.osm_id,
          rp.pos,
          n.lon,
          n.lat
        FROM {tbl_prefix}_way_refs rp
        INNER JOIN {tbl_prefix}_nodes n ON rp.node_id = n.node_id;

        CREATE TEMP TABLE {tbl_prefix}_geom AS
        SELECT
          osm_id,
          ST_MakeLine(list(ST_Point(lon, lat) ORDER BY pos)) AS geom
        FROM {tbl_prefix}_way_pts
        GROUP BY osm_id
        HAVING count(*) >= 2;

        CREATE TEMP TABLE {tbl_prefix}_rels AS
        SELECT
          id AS rel_id,
          tags['name'] AS rel_name,
          coalesce(tags['start_date:railway'], tags['start_date'], tags['opening_date']) AS rel_start_date,
          coalesce(tags['end_date:railway'], tags['end_date'], tags['closed']) AS rel_end_date,
          unnest(refs) AS member_id,
          unnest(ref_types) AS member_type
        FROM ST_ReadOSM('{pbf_path}')
        WHERE kind = 'relation'
          AND (
            tags['route'] IN ('railway', 'tracks', 'train', 'historic_railway')
            OR tags['disused:route'] IN ('railway', 'tracks', 'train')
            OR tags['abandoned:route'] IN ('railway', 'tracks', 'train')
            OR tags['razed:route'] IN ('railway', 'tracks', 'train')
            OR tags['historic'] = 'railway'
            OR map_contains(tags, 'railway')
          );

        CREATE TEMP TABLE {tbl_prefix}_way_rels AS
        SELECT
          member_id AS osm_id,
          string_agg(DISTINCT CAST(rel_id AS VARCHAR), ';') AS rel_ids,
          string_agg(DISTINCT rel_name, ' | ') FILTER (WHERE rel_name IS NOT NULL) AS rel_names,
          min(rel_start_date) FILTER (WHERE rel_start_date IS NOT NULL) AS rel_start_date,
          max(rel_end_date) FILTER (WHERE rel_end_date IS NOT NULL) AS rel_end_date
        FROM {tbl_prefix}_rels
        WHERE member_type = 'way'
        GROUP BY member_id;
        """

    sql_parts = [
        f"""
        SET threads = 63;
        SET temp_directory = '{TMP_ROOT}';
        LOAD spatial;
        SET geometry_always_xy = true;

        CREATE TEMP TABLE uk_countries AS
        SELECT CTRY24NM AS country_name, geom
        FROM ST_Read('{args.countries}');
        """,
        extract_pbf_sql(args.gb_pbf, "great-britain", "gb"),
        """
        CREATE TEMP TABLE gb_final AS
        SELECT
          w.osm_id,
          w.extract_region,
          w.tags,
          g.geom,
          r.rel_ids,
          r.rel_names,
          r.rel_start_date,
          r.rel_end_date
        FROM gb_raw_ways w
        INNER JOIN gb_geom g ON w.osm_id = g.osm_id
        LEFT JOIN gb_way_rels r ON w.osm_id = r.osm_id;
        """,
    ]

    if args.ni_pbf and os.path.exists(args.ni_pbf):
        sql_parts.append(extract_pbf_sql(args.ni_pbf, "northern-ireland", "ni"))
        sql_parts.append("""
        CREATE TEMP TABLE ni_poly AS
        SELECT geom FROM uk_countries WHERE country_name = 'Northern Ireland';

        CREATE TEMP TABLE ni_final AS
        SELECT
          w.osm_id,
          w.extract_region,
          w.tags,
          g.geom,
          r.rel_ids,
          r.rel_names,
          r.rel_start_date,
          r.rel_end_date
        FROM ni_raw_ways w
        INNER JOIN ni_geom g ON w.osm_id = g.osm_id
        CROSS JOIN ni_poly np
        LEFT JOIN ni_way_rels r ON w.osm_id = r.osm_id
        WHERE ST_Intersects(g.geom, np.geom)
          AND w.osm_id NOT IN (SELECT osm_id FROM gb_final);

        CREATE TEMP TABLE all_ways AS
        SELECT * FROM gb_final
        UNION ALL
        SELECT * FROM ni_final;
        """)
    else:
        sql_parts.append("""
        CREATE TEMP TABLE all_ways AS
        SELECT * FROM gb_final;
        """)

    tag_csv = TMP_ROOT / "way_tags_for_audit.csv"
    audit_csv = TMP_ROOT / "way_date_audit.csv"
    ways_parquet = TMP_ROOT / "all_ways.parquet"

    sql_parts.append(f"""
    CREATE TEMP TABLE all_ways_enriched AS
    SELECT
      w.osm_id,
      w.extract_region,
      coalesce(
        (SELECT c.country_name FROM uk_countries c WHERE ST_Intersects(ST_Centroid(w.geom), c.geom) LIMIT 1),
        (SELECT c.country_name FROM uk_countries c WHERE ST_Intersects(w.geom, c.geom) LIMIT 1),
        (SELECT c.country_name FROM uk_countries c WHERE ST_DWithin(w.geom, c.geom, 0.15) ORDER BY ST_Distance(w.geom, c.geom) LIMIT 1),
        CASE WHEN w.extract_region = 'northern-ireland' THEN 'Northern Ireland' ELSE 'Great Britain (offshore)' END
      ) AS country,
      round(ST_Length_Spheroid(w.geom), 2) AS length_m,
      CASE
        WHEN w.tags['railway:preserved'] = 'yes' AND w.tags['railway'] IN ('rail','narrow_gauge','light_rail','miniature','tram','funicular') THEN 'preserved'
        WHEN w.tags['railway'] IN ('abandoned','disused','razed','dismantled','historic','preserved') THEN w.tags['railway']
        WHEN map_contains(w.tags, 'abandoned:railway') THEN 'abandoned'
        WHEN map_contains(w.tags, 'disused:railway') THEN 'disused'
        WHEN map_contains(w.tags, 'razed:railway') THEN 'razed'
        WHEN map_contains(w.tags, 'dismantled:railway') THEN 'dismantled'
        WHEN map_contains(w.tags, 'demolished:railway') THEN 'demolished'
        WHEN map_contains(w.tags, 'removed:railway') THEN 'removed'
        WHEN map_contains(w.tags, 'was:railway') THEN 'was'
        WHEN map_contains(w.tags, 'historic:railway') OR w.tags['historic'] = 'railway' THEN 'historic'
        ELSE 'other'
      END AS lifecycle_status,
      coalesce(
        nullif(w.tags['abandoned:railway'], ''),
        nullif(w.tags['disused:railway'], ''),
        nullif(w.tags['razed:railway'], ''),
        nullif(w.tags['dismantled:railway'], ''),
        nullif(w.tags['demolished:railway'], ''),
        nullif(w.tags['removed:railway'], ''),
        nullif(w.tags['was:railway'], ''),
        nullif(w.tags['historic:railway'], ''),
        CASE WHEN w.tags['railway'] NOT IN ('abandoned','disused','razed','dismantled','historic','preserved') THEN w.tags['railway'] ELSE NULL END,
        'rail'
      ) AS historic_rail_type,
      w.tags['railway'] AS railway,
      w.tags['abandoned:railway'] AS abandoned_railway,
      w.tags['disused:railway'] AS disused_railway,
      w.tags['razed:railway'] AS razed_railway,
      w.tags['dismantled:railway'] AS dismantled_railway,
      w.tags['demolished:railway'] AS demolished_railway,
      w.tags['removed:railway'] AS removed_railway,
      w.tags['was:railway'] AS was_railway,
      w.tags['historic:railway'] AS historic_railway,
      w.tags['railway:preserved'] AS railway_preserved,
      w.tags['historic'] AS historic,
      w.tags['disused'] AS disused,
      w.tags['name'] AS name,
      w.tags['old_name'] AS old_name,
      w.tags['railway:name'] AS railway_name,
      w.tags['abandoned:name'] AS abandoned_name,
      w.tags['razed:name'] AS razed_name,
      w.tags['name:en'] AS name_en,
      w.tags['name:cy'] AS name_cy,
      w.tags['name:gd'] AS name_gd,
      w.tags['ref'] AS ref,
      w.tags['railway:ref'] AS railway_ref,
      w.tags['ref:lor'] AS ref_lor,
      w.tags['historic:ref'] AS historic_ref,
      w.tags['elr'] AS elr,
      w.tags['operator'] AS operator,
      w.tags['historic:operator'] AS historic_operator,
      w.tags['abandoned:operator'] AS abandoned_operator,
      w.tags['operator:wikidata'] AS operator_wikidata,
      w.tags['wikidata'] AS wikidata,
      w.tags['wikipedia'] AS wikipedia,
      w.tags['description'] AS description,
      w.tags['note'] AS note,
      w.tags['source'] AS source,
      w.tags['source:start_date'] AS source_start_date,
      w.tags['source:end_date'] AS source_end_date,
      w.tags['source:opening_date'] AS source_opening_date,
      w.tags['usage'] AS usage,
      w.tags['service'] AS service,
      w.tags['passenger'] AS passenger,
      w.tags['railway:traffic_mode'] AS railway_traffic_mode,
      w.tags['gauge'] AS gauge,
      w.tags['razed:gauge'] AS razed_gauge,
      w.tags['loading_gauge'] AS loading_gauge,
      w.tags['tracks'] AS tracks,
      w.tags['electrified'] AS electrified,
      w.tags['voltage'] AS voltage,
      w.tags['frequency'] AS frequency,
      w.tags['maxspeed'] AS maxspeed,
      w.tags['bridge'] AS bridge,
      w.tags['historic:bridge'] AS historic_bridge,
      w.tags['demolished:bridge'] AS demolished_bridge,
      w.tags['razed:bridge'] AS razed_bridge,
      w.tags['tunnel'] AS tunnel,
      w.tags['historic:tunnel'] AS historic_tunnel,
      w.tags['embankment'] AS embankment,
      w.tags['cutting'] AS cutting,
      w.tags['layer'] AS layer,
      w.tags['heritage'] AS heritage,
      w.tags['highway'] AS highway,
      w.tags['cycleway'] AS cycleway,
      w.tags['foot'] AS foot,
      w.tags['bicycle'] AS bicycle,
      w.tags['surface'] AS surface,
      w.tags['designation'] AS designation,
      w.tags['tracktype'] AS tracktype,
      w.tags['access'] AS access,
      w.tags['route'] AS route,
      w.tags['start_date'] AS start_date,
      w.tags['end_date'] AS end_date,
      w.tags['start_date:railway'] AS start_date_railway,
      w.tags['end_date:railway'] AS end_date_railway,
      w.tags['opening_date'] AS opening_date,
      w.tags['opened'] AS opened,
      w.tags['closed'] AS closed,
      w.tags['closed_date'] AS closed_date,
      w.tags['start_date_2'] AS start_date_2,
      w.tags['year_of_construction'] AS year_of_construction,
      w.tags['check_date'] AS check_date,
      w.rel_ids,
      w.rel_names,
      w.rel_start_date,
      w.rel_end_date,
      CAST(to_json(w.tags) AS VARCHAR) AS other_tags_json,
      w.geom
    FROM all_ways w;

    COPY all_ways_enriched TO '{ways_parquet}' (FORMAT PARQUET);
    COPY (
      SELECT osm_id, lifecycle_status, name, highway, railway_preserved,
             start_date, end_date, start_date_railway, end_date_railway,
             opening_date, opened, closed, closed_date, year_of_construction
      FROM all_ways_enriched
    ) TO '{tag_csv}' (HEADER, DELIMITER ',');
    """)

    print("[1/3] Extracting OSM railway ways, geometries, relations & countries via DuckDB...")
    run_duckdb("\n".join(sql_parts))

    print("[2/3] Parsing and auditing active-railway start/end dates...")
    with open(tag_csv, newline="", encoding="utf-8") as fin, \
         open(audit_csv, "w", newline="", encoding="utf-8") as fout:
        reader = csv.DictReader(fin)
        fieldnames = [
            "osm_id", "rail_start_raw", "rail_end_raw",
            "rail_start_norm", "rail_end_norm",
            "rail_start_year", "rail_end_year",
            "rail_start_precision", "rail_end_precision",
            "date_attribution_flag",
            "has_accurate_rail_start", "has_accurate_rail_end",
            "has_accurate_rail_interval",
        ]
        writer = csv.DictWriter(fout, fieldnames=fieldnames)
        writer.writeheader()
        for row in reader:
            writer.writerow(classify_dates(row))

    if out_path.exists():
        out_path.unlink()

    print(f"[3/3] Writing GeoPackage to {out_path} ...")
    export_sql = f"""
    SET threads = 63;
    SET temp_directory = '{TMP_ROOT}';
    LOAD spatial;
    SET geometry_always_xy = true;

    CREATE TEMP TABLE audit AS
    SELECT
      CAST(osm_id AS BIGINT) AS osm_id,
      nullif(rail_start_raw, '') AS rail_start_raw,
      nullif(rail_end_raw, '') AS rail_end_raw,
      nullif(rail_start_norm, '') AS rail_start_norm,
      nullif(rail_end_norm, '') AS rail_end_norm,
      TRY_CAST(nullif(rail_start_year, '') AS INTEGER) AS rail_start_year,
      TRY_CAST(nullif(rail_end_year, '') AS INTEGER) AS rail_end_year,
      rail_start_precision,
      rail_end_precision,
      date_attribution_flag,
      CAST(has_accurate_rail_start AS INTEGER) = 1 AS has_accurate_rail_start,
      CAST(has_accurate_rail_end AS INTEGER) = 1 AS has_accurate_rail_end,
      CAST(has_accurate_rail_interval AS INTEGER) = 1 AS has_accurate_rail_interval
    FROM read_csv('{audit_csv}', header=true, all_varchar=true);

    COPY (
      SELECT
        w.* EXCLUDE (geom, other_tags_json),
        a.rail_start_raw,
        a.rail_end_raw,
        a.rail_start_norm,
        a.rail_end_norm,
        a.rail_start_year,
        a.rail_end_year,
        a.rail_start_precision,
        a.rail_end_precision,
        a.date_attribution_flag,
        a.has_accurate_rail_start,
        a.has_accurate_rail_end,
        a.has_accurate_rail_interval,
        w.other_tags_json,
        w.geom
      FROM read_parquet('{ways_parquet}') w
      INNER JOIN audit a ON w.osm_id = a.osm_id
      ORDER BY w.country, w.lifecycle_status, w.osm_id
    ) TO '{out_path}'
    WITH (FORMAT GDAL, DRIVER 'GPKG', LAYER_NAME 'uk_historic_rail_osm', SRS 'EPSG:4326');
    """
    run_duckdb(export_sql)
    print(f"Done! Size: {out_path.stat().st_size / (1024*1024):.2f} MiB")


if __name__ == "__main__":
    main()
