#!/usr/bin/env python3
"""
Build the integrated Silver medallion database (/data/silver/uktransit/uktransit.duckdb)
and 5 publication-ready multi-source Parquet datasets under /data/silver/uktransit/publication/.

Uses only Python 3 stdlib (zipfile, xml.etree.ElementTree, csv, json, re, math)
plus DuckDB CLI (/home/rbn/bin/duckdb -dark-mode) so it runs cleanly with zero
external Python package dependencies.
"""

import csv
import glob
import json
import math
import os
import re
import subprocess
import tempfile
import zipfile
import xml.etree.ElementTree as ET
from pathlib import Path

BRONZE = Path(os.environ.get("UKTRANSIT_DATA_DIRECTORY", "/data/bronze/uktransit"))
SILVER = Path(os.environ.get("UKTRANSIT_PARQUET_DIRECTORY", "/data/silver/uktransit"))
PUB = SILVER / "publication"
TMP = SILVER / "tmp_build"
DUCKDB_BIN = "/home/rbn/bin/duckdb"

PUB.mkdir(parents=True, exist_ok=True)
TMP.mkdir(parents=True, exist_ok=True)

NS = {
    "table": "urn:oasis:names:tc:opendocument:xmlns:table:1.0",
    "text": "urn:oasis:names:tc:opendocument:xmlns:text:1.0",
}

NOTE_RE = re.compile(r"\[note[^\]]*\]|\[[a-zA-Z]\]")


def clean_str(s):
    if s is None:
        return ""
    return NOTE_RE.sub("", str(s)).strip()


def clean_num(s):
    if s is None:
        return None
    t = NOTE_RE.sub("", str(s)).replace(",", "").strip()
    if t in ("", "-", "..", "NA", "N/A", "z", "x", "w", "u", "c"):
        return None
    try:
        return float(t)
    except ValueError:
        return None


def parse_year_start(label):
    if not label:
        return None
    t = clean_str(label)
    m = re.search(r"(18\d{2}|19\d{2}|20\d{2})", t)
    if not m:
        return None
    y = int(m.group(1))
    # DfT "Year ending March 2005" -> financial year starting 2004? Wait: keep label explicit and use calendar/FY start consistently:
    # For "Apr YYYY to Mar YYYY+1" or "YYYY/YY+1": start year is YYYY.
    # For "Year ending March YYYY" (single year e.g. 2005 = 2004/05): return YYYY - 1? Keep exact label in `period` and integer year in `year_start`!
    return y


def osgb36_to_wgs84(easting, northing):
    """Helmert approximation OSGB36 (EPSG:27700) -> WGS84 (lon, lat), accurate to ~5m."""
    E = float(easting)
    N = float(northing)
    a, b = 6377563.396, 6356256.909
    F0 = 0.9996012717
    lat0 = math.radians(49.0)
    lon0 = math.radians(-2.0)
    N0, E0 = -100000.0, 400000.0
    e2 = 1.0 - (b * b) / (a * a)
    n = (a - b) / (a + b)
    n2, n3 = n * n, n * n * n
    lat, M = lat0, 0.0
    while True:
        lat = (N - N0 - M) / (a * F0) + lat
        Ma = (1 + n + (5 / 4) * n2 + (5 / 4) * n3) * (lat - lat0)
        Mb = (3 * n + 3 * n * n + (21 / 8) * n3) * math.sin(lat - lat0) * math.cos(lat + lat0)
        Mc = ((15 / 8) * n2 + (15 / 8) * n3) * math.sin(2 * (lat - lat0)) * math.cos(2 * (lat + lat0))
        Md = (35 / 24) * n3 * math.sin(3 * (lat - lat0)) * math.cos(3 * (lat + lat0))
        M = b * F0 * (Ma - Mb + Mc - Md)
        if abs(N - N0 - M) < 1e-5:
            break
    cos_lat, sin_lat, tan_lat = math.cos(lat), math.sin(lat), math.tan(lat)
    nu = a * F0 / math.sqrt(1 - e2 * sin_lat * sin_lat)
    rho = a * F0 * (1 - e2) / ((1 - e2 * sin_lat * sin_lat) ** 1.5)
    eta2 = nu / rho - 1
    VII = tan_lat / (2 * rho * nu)
    VIII = tan_lat / (24 * rho * (nu ** 3)) * (5 + 3 * tan_lat * tan_lat + eta2 - 9 * tan_lat * tan_lat * eta2)
    IX = tan_lat / (720 * rho * (nu ** 5)) * (61 + 90 * tan_lat * tan_lat + 45 * (tan_lat ** 4))
    X = 1.0 / (cos_lat * nu)
    XI = 1.0 / (6 * cos_lat * (nu ** 3)) * (nu / rho + 2 * tan_lat * tan_lat)
    XII = 1.0 / (120 * cos_lat * (nu ** 5)) * (5 + 28 * tan_lat * tan_lat + 24 * (tan_lat ** 4))
    XIIA = 1.0 / (5040 * cos_lat * (nu ** 7)) * (61 + 662 * tan_lat * tan_lat + 1320 * (tan_lat ** 4) + 720 * (tan_lat ** 6))
    dE = E - E0
    lat_os = lat - VII * dE**2 + VIII * dE**4 - IX * dE**6
    lon_os = lon0 + X * dE - XI * dE**3 + XII * dE**5 - XIIA * dE**7
    # Airy1830 -> WGS84 Helmert shift
    sin_p, cos_p = math.sin(lat_os), math.cos(lat_os)
    sin_l, cos_l = math.sin(lon_os), math.cos(lon_os)
    v = a / math.sqrt(1 - e2 * sin_p**2)
    x1, y1, z1 = v * cos_p * cos_l, v * cos_p * sin_l, (1 - e2) * v * sin_p
    tx, ty, tz = 446.448, -125.157, 542.060
    s = -20.4894e-6
    rx, ry, rz = math.radians(0.1502 / 3600), math.radians(0.2470 / 3600), math.radians(0.8421 / 3600)
    x2 = tx + (1 + s) * x1 + (-rz) * y1 + ry * z1
    y2 = ty + rz * x1 + (1 + s) * y1 + (-rx) * z1
    z2 = tz + (-ry) * x1 + rx * y1 + (1 + s) * z1
    a2, b2 = 6378137.0, 6356752.3142
    e2_w = 1 - (b2 * b2) / (a2 * a2)
    p = math.hypot(x2, y2)
    lat_w = math.atan2(z2, p * (1 - e2_w))
    for _ in range(8):
        v2 = a2 / math.sqrt(1 - e2_w * math.sin(lat_w)**2)
        lat_w = math.atan2(z2 + e2_w * v2 * math.sin(lat_w), p)
    lon_w = math.atan2(y2, x2)
    return round(math.degrees(lon_w), 6), round(math.degrees(lat_w), 6)


def read_ods_sheet(ods_path, sheet_name):
    with zipfile.ZipFile(ods_path) as z:
        root = ET.fromstring(z.read("content.xml"))
    for s in root.findall(".//table:table", NS):
        if s.attrib.get("{urn:oasis:names:tc:opendocument:xmlns:table:1.0}name") == sheet_name:
            rows = []
            for r in s.findall("table:table-row", NS):
                rep_r = int(r.attrib.get("{urn:oasis:names:tc:opendocument:xmlns:table:1.0}number-rows-repeated", "1"))
                if rep_r > 50:
                    continue
                vals = []
                for c in r.findall("table:table-cell", NS):
                    rep_c = int(c.attrib.get("{urn:oasis:names:tc:opendocument:xmlns:table:1.0}number-columns-repeated", "1"))
                    txt = "".join(t.text or "" for t in c.findall(".//text:p", NS)).strip()
                    if rep_c > 60 and not txt:
                        break
                    vals.extend([txt] * min(rep_c, 60))
                while vals and vals[-1] == "":
                    vals.pop()
                if vals:
                    rows.append(vals)
            return rows
    raise KeyError(f"Sheet {sheet_name!r} not found in {ods_path}")


def run_duckdb(sql, db_path=":memory:"):
    with tempfile.NamedTemporaryFile("w", suffix=".sql", delete=False) as tf:
        tf.write(sql)
        sql_path = tf.name
    try:
        args = [DUCKDB_BIN, "-dark-mode", "-bail", "-batch", "-list", "-noheader"]
        if db_path != ":memory:":
            args.append(str(db_path))
        with open(sql_path, "r") as stdin_f:
            res = subprocess.run(args, stdin=stdin_f, capture_output=True, text=True)
        if res.returncode != 0:
            raise RuntimeError(f"DuckDB failed:\n{res.stderr}\n{res.stdout}")
        return res.stdout
    finally:
        os.unlink(sql_path)


# ==============================================================================
# 1. Extract ORR Tables (6329, 1415a, 1415b, 1220) + DfT ODS Longitudinal Tables
# ==============================================================================
print("[1/5] Extracting ORR 6329, 1415, 1220 and DfT/Devolved longitudinal tables...")

# 1a. ORR 6329 Station Attributes -> CSV with WGS84 lon/lat
rows_6329 = read_ods_sheet(
    BRONZE / "orr/tables/table-6329-station-attributes-for-all-mainline-stations.ods",
    "6329_station_attributes",
)
hdr_6329 = rows_6329[3]
with open(TMP / "orr_6329.csv", "w", newline="") as f:
    w = csv.writer(f)
    w.writerow([
        "station_name", "nlc", "crs_code", "region", "la_district", "la_county",
        "la_code", "combined_authority", "constituency", "itl2_name", "itl2_code",
        "easting", "northing", "lon", "lat", "facility_owner", "station_group",
        "travelcard_area", "nr_region",
    ])
    for r in rows_6329[4:]:
        r = r + [""] * max(0, 17 - len(r))
        if not r[0] or r[0].startswith("Note"):
            continue
        e, n = clean_num(r[11]), clean_num(r[12])
        lon, lat = osgb36_to_wgs84(e, n) if (e and n) else (None, None)
        w.writerow([
            clean_str(r[0]), clean_str(r[1]), clean_str(r[2]), clean_str(r[3]),
            clean_str(r[4]), clean_str(r[5]), clean_str(r[6]), clean_str(r[7]),
            clean_str(r[8]), clean_str(r[9]), clean_str(r[10]), e, n, lon, lat,
            clean_str(r[13]), clean_str(r[14]), clean_str(r[15]), clean_str(r[16]),
        ])

# 1b. ORR 1415a (Entries/Exits) + 1415b (Interchanges) -> Tidy Long CSV (1997-2026)
rows_1415a = read_ods_sheet(
    BRONZE / "orr/tables/table-1415-time-series-of-passenger-entries-and-exits-and-interchanges-by-station.ods",
    "1415a_Entries_and_Exits",
)
rows_1415b = read_ods_sheet(
    BRONZE / "orr/tables/table-1415-time-series-of-passenger-entries-and-exits-and-interchanges-by-station.ods",
    "1415b_Interchanges",
)

def parse_1415(rows):
    hdr = rows[3]
    yr_cols = [(i, clean_str(c)) for i, c in enumerate(hdr) if i >= 6 and "to" in c]
    out = {}
    for r in rows[4:]:
        if len(r) < 6 or not r[1] or r[1].lower().startswith("total"):
            continue
        st_name = clean_str(r[1])
        tlc = clean_str(r[2])
        nlc = clean_str(r[3])
        reg = clean_str(r[4])
        la = clean_str(r[5])
        key = (nlc if nlc else st_name, tlc if tlc else st_name, st_name)
        for idx, fy in yr_cols:
            val = clean_num(r[idx]) if idx < len(r) else None
            m = re.search(r"Apr\s+(\d{4})", fy)
            yr_start = int(m.group(1)) if m else None
            out[(st_name, tlc, nlc, fy)] = (reg, la, yr_start, val)
    return out

ee_map = parse_1415(rows_1415a)
ic_map = parse_1415(rows_1415b)
all_keys = sorted(set(ee_map.keys()) | set(ic_map.keys()))
with open(TMP / "orr_1415_long.csv", "w", newline="") as f:
    w = csv.writer(f)
    w.writerow(["station_name", "crs_code", "nlc", "region", "la_name", "financial_year", "year_start", "entries_exits", "interchanges"])
    for k in all_keys:
        ee = ee_map.get(k)
        ic = ic_map.get(k)
        reg = (ee or ic)[0]
        la = (ee or ic)[1]
        ys = (ee or ic)[2]
        ee_val = ee[3] if ee else None
        ic_val = ic[3] if ic else None
        if ee_val is None and ic_val is None:
            continue
        w.writerow([k[0], k[1], k[2], reg, la, k[3], ys, ee_val, ic_val])

# 1c. Longitudinal Multi-Source Table (1872/1950-2026) -> TMP/longitudinal_all.csv
long_rows = []
def add_long(geo, mode, metric, unit, ptype, period, ystart, val, org, tbl):
    if val is None or ystart is None:
        return
    long_rows.append([geo, mode, metric, unit, ptype, period, ystart, val, org, tbl])

# ORR 1220 (1872-2026 Heavy Rail Passenger Journeys)
r_1220 = read_ods_sheet(BRONZE / "orr/tables/table-1220-passenger-journeys.ods", "1220_Passenger_journeys")
for r in r_1220[5:]:
    if len(r) >= 2:
        p = clean_str(r[0])
        val = clean_num(r[1])
        m = re.search(r"(18\d{2}|19\d{2}|20\d{2})", p)
        if m and val is not None:
            ptype = "financial_year" if "Apr" in p else "calendar_year"
            add_long("Great Britain", "National Rail", "passenger_journeys", "millions", ptype, p, int(m.group(1)), val, "ORR", "Table 1220")

# DfT BUS01a_hist (1950-2004/05)
r_b01h = read_ods_sheet(BRONZE / "dft/bus/bus01_hist.ods", "BUS01a_hist")
for r in r_b01h[7:]:
    if len(r) >= 4 and clean_str(r[2]) == "Local bus services":
        p = clean_str(r[0])
        m = re.search(r"(19\d{2}|20\d{2})", p)
        val = clean_num(r[3])
        if m and val is not None:
            ptype = "financial_year" if "/" in p else "calendar_year"
            add_long(clean_str(r[1]), "Local Bus", "passenger_journeys", "millions", ptype, p, int(m.group(1)), val, "DfT", "BUS01a_hist")

# DfT BUS01a (2004/05-2025/26, Year ending March YYYY -> FY start YYYY-1)
r_b01 = read_ods_sheet(BRONZE / "dft/bus/bus01.ods", "BUS01a")
hdr_b01 = [clean_str(c) for c in r_b01[7]]
for r in r_b01[8:]:
    p = clean_str(r[0])
    m = re.match(r"^(20\d{2})$", p)
    if not m:
        continue
    yr_end = int(m.group(1))
    for i in range(1, min(len(r), len(hdr_b01))):
        val = clean_num(r[i])
        if val is not None and hdr_b01[i]:
            add_long(hdr_b01[i], "Local Bus", "passenger_journeys", "millions", "financial_year", f"{yr_end-1}/{str(yr_end)[2:]}", yr_end - 1, val, "DfT", "BUS01a")

# DfT BUS02a_km_hist & BUS02a_km (Bus vehicle km)
r_b02h = read_ods_sheet(BRONZE / "dft/bus/bus02_km_hist.ods", "BUS02a_km_hist")
for r in r_b02h[7:]:
    if len(r) >= 5 and "Local" in clean_str(r[2]) and "total" in clean_str(r[3]).lower():
        p = clean_str(r[0])
        m = re.search(r"(19\d{2}|20\d{2})", p)
        val = clean_num(r[4])
        if m and val is not None:
            add_long(clean_str(r[1]), "Local Bus", "vehicle_km", "millions", "financial_year" if "/" in p else "calendar_year", p, int(m.group(1)), val, "DfT", "BUS02a_km_hist")

r_b02 = read_ods_sheet(BRONZE / "dft/bus/bus02_km.ods", "BUS02a_km")
hdr_b02 = [clean_str(c) for c in r_b02[7]]
for r in r_b02[8:]:
    if len(r) < 3 or "all" not in clean_str(r[1]).lower():
        continue
    p = clean_str(r[0])
    m = re.match(r"^(20\d{2})$", p)
    if not m:
        continue
    yr_end = int(m.group(1))
    for i in range(2, min(len(r), len(hdr_b02))):
        val = clean_num(r[i])
        if val is not None and hdr_b02[i]:
            add_long(hdr_b02[i], "Local Bus", "vehicle_km", "millions", "financial_year", f"{yr_end-1}/{str(yr_end)[2:]}", yr_end - 1, val, "DfT", "BUS02a_km")

# DfT LRT0101 (Light rail & tram systems 1983/84-2025/26) + LRT9901a/9902a/9903a
r_lrt = read_ods_sheet(BRONZE / "dft/lrt/lrt0101.ods", "LRT0101")
hdr_lrt = [clean_str(c) for c in r_lrt[7]]
for r in r_lrt[8:]:
    p = clean_str(r[0])
    m = re.match(r"^(19\d{2}|20\d{2})$", p)
    if not m:
        continue
    yr_end = int(m.group(1))
    for i in range(1, min(len(r), len(hdr_lrt))):
        val = clean_num(r[i])
        if val is not None and hdr_lrt[i]:
            geo = hdr_lrt[i] if hdr_lrt[i] in ("England", "England outside of London") else "Great Britain"
            add_long(geo, hdr_lrt[i], "passenger_journeys", "millions", "financial_year", f"{yr_end-1}/{str(yr_end)[2:]}", yr_end - 1, val, "DfT", "LRT0101")

for fname, sh, sys_name in [
    ("lrt9901.ods", "LRT9901a", "London Underground"),
    ("lrt9902.ods", "LRT9902a", "Glasgow Subway"),
    ("lrt9903.ods", "LRT9903a", "Edinburgh Trams"),
]:
    rows = read_ods_sheet(BRONZE / "dft/lrt" / fname, sh)
    for r in rows[7:]:
        if not r:
            continue
        p = clean_str(r[0])
        m = re.match(r"^(19\d{2}|20\d{2})", p)
        if not m:
            continue
        val_col = 3 if fname == "lrt9901.ods" else 1
        val = clean_num(r[val_col]) if val_col < len(r) else None
        if val is not None:
            geo = "London" if "London" in sys_name else "Scotland"
            add_long(geo, sys_name, "passenger_journeys", "millions", "financial_year", p, int(m.group(1)), val, "DfT", sh)

# DfT TSGB0102 (1950-2025 modal journeys) & TSGB0101a (1952-2025 billion pkm)
r_t02 = read_ods_sheet(BRONZE / "dft/tsgb_modal/tsgb0102.ods", "TSGB0102")
hdr_t02 = [clean_str(c) for c in r_t02[5]]
for r in r_t02[6:]:
    p = clean_str(r[0])
    m = re.match(r"^(19\d{2}|20\d{2})", p)
    if not m:
        continue
    for i in range(1, min(len(r), len(hdr_t02))):
        val = clean_num(r[i])
        if val is not None and hdr_t02[i]:
            add_long("Great Britain", hdr_t02[i], "passenger_journeys", "millions", "calendar_year", p, int(m.group(1)), val, "DfT", "TSGB0102")

r_t01 = read_ods_sheet(BRONZE / "dft/tsgb_modal/tsgb0101.ods", "TSGB0101a")
hdr_t01 = [clean_str(c) for c in r_t01[4]]
for r in r_t01[5:]:
    p = clean_str(r[0])
    m = re.match(r"^(19\d{2}|20\d{2})", p)
    if not m:
        continue
    for i in range(1, min(len(r), len(hdr_t01))):
        val = clean_num(r[i])
        if val is not None and hdr_t01[i]:
            add_long("Great Britain", hdr_t01[i], "passenger_km", "billions", "calendar_year", p, int(m.group(1)), val, "DfT", "TSGB0101a")

# DfT SPAS0201 (Domestic Sea/Ferry passengers 2003-2025, thousands -> convert to millions)
r_sp = read_ods_sheet(BRONZE / "dft/spas/spas0201.ods", "SPAS0201")
hdr_sp = [clean_str(c) for c in r_sp[6]]
for r in r_sp[7:]:
    if len(r) < 4:
        continue
    area, route = clean_str(r[1]), clean_str(r[2])
    if "total" in route.lower() or "all" in route.lower() or "total" in clean_str(r[0]).lower():
        for i in range(3, min(len(r), len(hdr_sp))):
            m = re.match(r"^(20\d{2})$", hdr_sp[i])
            val = clean_num(r[i])
            if m and val is not None:
                add_long(f"UK Domestic Ferry ({area or route})", "Domestic Ferry", "passenger_journeys", "millions", "calendar_year", hdr_sp[i], int(m.group(1)), round(val / 1000.0, 4), "DfT", "SPAS0201")

# StatsWales Bus Journeys (1994/95-2024/25)
sw_file = BRONZE / "wales/statswales/statswales_2e94cd73-7ed8-453c-b59c-f8a8be235f3a.csv"
if sw_file.exists():
    with open(sw_file, newline="", encoding="utf-8-sig") as f:
        for row in csv.DictReader(f):
            val = clean_num(row.get("Data values"))
            yr = row.get("Year", "")
            reg = row.get("Region", "")
            m = re.match(r"^(19\d{2}|20\d{2})", yr)
            if m and val is not None:
                add_long(reg, "Local Bus", "passenger_journeys", "millions", "financial_year", yr, int(m.group(1)), val, "StatsWales", "2e94cd73")

# NISRA JOURMONTH (Monthly NI Bus & Rail 2019-2026)
ni_file = BRONZE / "ni/nisra/nisra_JOURMONTH.csv"
if ni_file.exists():
    with open(ni_file, newline="", encoding="utf-8-sig") as f:
        for row in csv.DictReader(f):
            val = clean_num(row.get("VALUE"))
            mo = row.get("Month", "")
            mode = row.get("Transport Mode", "")
            m = re.match(r"^(20\d{2})M(\d{2})$", mo)
            if m and val is not None:
                add_long("Northern Ireland", f"NI {mode}", "passenger_journeys", "millions", "monthly", mo, int(m.group(1)), val, "NISRA", "JOURMONTH")

# London Datastore ep8ow (TfL 4-weekly journeys by mode, 2010-2026)
ep8_file = BRONZE / "tfl/london_datastore/ep8ow/tfl-journeys-type.csv"
if ep8_file.exists():
    with open(ep8_file, newline="", encoding="utf-8-sig") as f:
        reader = csv.DictReader(f)
        mode_cols = [c for c in reader.fieldnames if "journeys" in c.lower()]
        for row in reader:
            p = row.get("Period and Financial year", "")
            pb = row.get("Period beginning", "")
            m = re.search(r"(\d{2})$", pb)
            yr = int("20" + m.group(1)) if m else None
            for mc in mode_cols:
                val = clean_num(row.get(mc))
                if val is not None and yr:
                    mode_clean = re.sub(r"\s*journeys.*$", "", mc, flags=re.I).strip()
                    add_long("London", mode_clean, "passenger_journeys", "millions", "tfl_4week_period", p, yr, val, "TfL/London Datastore", "ep8ow")

with open(TMP / "longitudinal_all.csv", "w", newline="") as f:
    w = csv.writer(f)
    w.writerow(["geography", "mode", "metric", "unit", "period_type", "period", "year_start", "value", "source_org", "source_table"])
    w.writerows(long_rows)
print(f"  Wrote {len(long_rows)} longitudinal rows.")


# ==============================================================================
# 2. Build Publication Datasets 1, 2, 3, 5 via DuckDB + Spatial GeoParquet
# ==============================================================================
print("[2/5] Building gb_stops_master, uk_rail_station_panel, longitudinal, and london_multimodal_demand in DuckDB...")

# Locate files dynamically
naptan_csv = sorted((BRONZE / "naptan").glob("naptan_all_*.csv"))[-1]
nptg_csv = sorted((BRONZE / "nptg").glob("nptg_localities_*.csv"))[-1]
davwheat_csv = BRONZE / "rail/gis/davwheat_stations.csv"
tiploc_csv = BRONZE / "rail/gis/raileasy_filtered_tiplocs.csv"
corpus_json = BRONZE / "rail/gis/raileasy_corpus.json"
ni_bus_csv = BRONZE / "ni/opendatani/translink-bus-stop-list/translink-bus-stop-list.csv"
ni_rail_csv = BRONZE / "ni/opendatani/northern-ireland-railways-stations/translink_rail_stations.csv"
bl_tsv = BRONZE / "history/bl_stopsgb_stations.tsv"
orr_3130a_csv = BRONZE / "orr/api/orr_performance_3130a.csv"
tfl_counts_csv = SILVER / "tmp_tfl_station_counts.csv"
tfl_footfall_glob = str(BRONZE / "tfl/crowding/Network Demand/StationFootfall_*.csv")

# Ensure NI Translink bus CSV is clean UTF-8 (upstream file contains cp1252 smart quotes)
ni_bus_utf8 = TMP / "ni_bus_utf8.csv"
ni_bus_utf8.write_text(ni_bus_csv.read_bytes().decode("cp1252", errors="replace"), encoding="utf-8")

# Extract CORPUS mapping (NLC -> CRS, TIPLOC, STANOX) via Python stdlib json
with open(corpus_json) as f:
    corpus_data = json.load(f)
tiploc_rows = corpus_data.get("TIPLOCDATA", corpus_data if isinstance(corpus_data, list) else [])
with open(TMP / "corpus_clean.csv", "w", newline="") as f:
    w = csv.writer(f)
    w.writerow(["nlc", "crs_code", "tiploc", "stanox", "nlc_desc"])
    seen_c = set()
    for row in tiploc_rows:
        nlc = str(row.get("NLC") or "").strip()
        crs = str(row.get("3ALPHA") or "").strip()
        tip = str(row.get("TIPLOC") or "").strip()
        stx = str(row.get("STANOX") or "").strip()
        dsc = str(row.get("NLCDESC") or "").strip()
        if crs or tip:
            k = (nlc, crs, tip)
            if k not in seen_c:
                seen_c.add(k)
                w.writerow([nlc[:4] if len(nlc) >= 4 else nlc, crs, tip, stx, dsc])

db_path = SILVER / "uktransit.duckdb"
if db_path.exists():
    db_path.unlink()

sql_build = f"""
LOAD spatial;

-- Reference raw helpers
CREATE OR REPLACE TABLE raw_nptg AS
SELECT NptgLocalityCode, LocalityName, ParentLocalityName, AdministrativeAreaCode, NptgDistrictCode
FROM read_csv('{nptg_csv}', delim=',', quote='"', escape='"', all_varchar=true, header=true);

CREATE OR REPLACE TABLE raw_orr_6329 AS
SELECT
  station_name, nlc, crs_code, region, la_district, la_county, la_code,
  combined_authority, constituency, itl2_name, itl2_code,
  TRY_CAST(easting AS DOUBLE) AS easting,
  TRY_CAST(northing AS DOUBLE) AS northing,
  TRY_CAST(lon AS DOUBLE) AS lon,
  TRY_CAST(lat AS DOUBLE) AS lat,
  facility_owner, station_group, travelcard_area, nr_region
FROM read_csv('{TMP / "orr_6329.csv"}', delim=',', quote='"', escape='"', all_varchar=true, header=true);

CREATE OR REPLACE TABLE raw_davwheat AS
SELECT stationName, TRY_CAST(lat AS DOUBLE) AS lat, TRY_CAST(long AS DOUBLE) AS lon, crsCode, constituentCountry
FROM read_csv('{davwheat_csv}', delim=',', quote='"', escape='"', header=true);

CREATE OR REPLACE TABLE raw_corpus AS
SELECT * FROM read_csv('{TMP / "corpus_clean.csv"}', delim=',', quote='"', escape='"', all_varchar=true, header=true);

CREATE OR REPLACE TABLE raw_bl_stopsgb AS
SELECT
  Station AS bl_station_name,
  TRY_CAST(substr(Opening, 1, 4) AS INTEGER) AS opening_year,
  TRY_CAST(substr(Closing, 1, 4) AS INTEGER) AS closing_year,
  TRY_CAST(selected_entity_latitude AS DOUBLE) AS lat,
  TRY_CAST(selected_entity_longitude AS DOUBLE) AS lon,
  selected_entity AS wikidata_id
FROM read_csv('{bl_tsv}', delim='\t', quote='"', escape='"', header=true, ignore_errors=true);

-- Dataset 1: gb_stops_master (GB NaPTAN + ORR Rail + NI Translink Bus & Rail)
CREATE OR REPLACE TABLE corpus_tiploc AS
SELECT upper(tiploc) AS tiploc_u, min(crs_code) AS crs_code
FROM raw_corpus
WHERE tiploc <> ''
GROUP BY upper(tiploc);

CREATE OR REPLACE TABLE raw_naptan AS
SELECT
  *,
  CASE WHEN substr(ATCOCode, 1, 3) = '910' THEN upper(substr(ATCOCode, 5)) ELSE NULL END AS tiploc_join
FROM read_csv('{naptan_csv}', delim=',', quote='"', escape='"', all_varchar=true, header=true);

CREATE OR REPLACE TABLE naptan_enriched AS
SELECT
  'GB_NAPTAN_' || n.ATCOCode AS stop_uid,
  CASE
    WHEN substr(n.ATCOCode, 1, 2) IN ('51','52','53','54','55','56','57','58','59') THEN 'Wales'
    WHEN substr(n.ATCOCode, 1, 1) = '6' THEN 'Scotland'
    ELSE 'Great Britain'
  END AS country,
  CASE
    WHEN n.StopType IN ('RLY','RPL','RSE') THEN 'rail'
    WHEN n.StopType IN ('MET','PLT','TMU') THEN 'metro_tram'
    WHEN n.StopType IN ('FER','FBT','FTD') THEN 'ferry'
    WHEN n.StopType IN ('AIR','GAT') THEN 'air'
    WHEN n.StopType IN ('BCE','BCS','BCQ','BCT','BST') THEN 'bus_coach'
    WHEN n.StopType = 'TXR' THEN 'taxi'
    ELSE coalesce(n.StopType, 'other')
  END AS stop_mode,
  n.ATCOCode AS atco_code,
  nullif(trim(n.NaptanCode), '') AS naptan_code,
  CASE WHEN substr(n.ATCOCode, 1, 3) = '910' THEN c.crs_code ELSE NULL END AS crs_code,
  CASE WHEN substr(n.ATCOCode, 1, 3) = '910' THEN coalesce(nullif(c.tiploc_u, ''), n.tiploc_join) ELSE NULL END AS tiploc,
  n.CommonName AS stop_name,
  coalesce(nullif(n.LocalityName, ''), l.LocalityName) AS locality_name,
  l.ParentLocalityName AS parent_locality,
  o.la_county AS la_name,
  o.la_code AS la_code,
  TRY_CAST(n.Longitude AS DOUBLE) AS lon,
  TRY_CAST(n.Latitude AS DOUBLE) AS lat,
  coalesce(nullif(n.Status, ''), 'active') AS status,
  'DfT NaPTAN+NPTG+CORPUS' AS source_priority
FROM raw_naptan n
LEFT JOIN raw_nptg l ON n.NptgLocalityCode = l.NptgLocalityCode
LEFT JOIN corpus_tiploc c ON n.tiploc_join = c.tiploc_u
LEFT JOIN raw_orr_6329 o ON c.crs_code = o.crs_code;

CREATE OR REPLACE TABLE raw_ni_bus AS
SELECT * FROM read_csv('{ni_bus_utf8}', delim=',', quote='"', escape='"', all_varchar=true, header=true);

CREATE OR REPLACE TABLE raw_ni_rail AS
SELECT * FROM read_csv('{ni_rail_csv}', delim=',', quote='"', escape='"', all_varchar=true, header=true);

CREATE OR REPLACE TABLE gb_stops_master AS
SELECT * FROM naptan_enriched
UNION ALL
SELECT
  'NI_BUS_' || LocationID AS stop_uid,
  'Northern Ireland' AS country,
  'bus_coach' AS stop_mode,
  PTI_REF_GIS AS atco_code,
  LocationID AS naptan_code,
  NULL::VARCHAR AS crs_code,
  NULL::VARCHAR AS tiploc,
  Stop_Name AS stop_name,
  DepotOpsArea AS locality_name,
  NULL::VARCHAR AS parent_locality,
  NULL::VARCHAR AS la_name,
  NULL::VARCHAR AS la_code,
  TRY_CAST(Longitude AS DOUBLE) AS lon,
  TRY_CAST(Latitude AS DOUBLE) AS lat,
  'active' AS status,
  'OpenDataNI Translink Bus' AS source_priority
FROM raw_ni_bus
UNION ALL
SELECT
  'NI_RAIL_' || OID_ AS stop_uid,
  'Northern Ireland' AS country,
  'rail' AS stop_mode,
  NULL::VARCHAR AS atco_code,
  OID_ AS naptan_code,
  NULL::VARCHAR AS crs_code,
  NULL::VARCHAR AS tiploc,
  NAME AS stop_name,
  NULL::VARCHAR AS locality_name,
  NULL::VARCHAR AS parent_locality,
  NULL::VARCHAR AS la_name,
  NULL::VARCHAR AS la_code,
  TRY_CAST(Long AS DOUBLE) AS lon,
  TRY_CAST(Lat AS DOUBLE) AS lat,
  'active' AS status,
  'OpenDataNI NIR' AS source_priority
FROM raw_ni_rail;

COPY (
  SELECT *,
    CASE WHEN lon BETWEEN -12 AND 3 AND lat BETWEEN 49 AND 62 THEN ST_Point(lon, lat) ELSE NULL END AS geometry
  FROM gb_stops_master
) TO '{PUB / "gb_stops_master.parquet"}' (FORMAT PARQUET, COMPRESSION ZSTD, COMPRESSION_LEVEL 15);

-- Dataset 2: uk_rail_station_panel_1997_2026
CREATE OR REPLACE TABLE orr_1415_long AS
SELECT
  station_name,
  nullif(crs_code, '') AS crs_code,
  nullif(nlc, '') AS nlc,
  nullif(region, '') AS region,
  nullif(la_name, '') AS la_name,
  financial_year,
  TRY_CAST(year_start AS INTEGER) AS year_start,
  TRY_CAST(entries_exits AS DOUBLE) AS entries_exits,
  TRY_CAST(interchanges AS DOUBLE) AS interchanges
FROM read_csv('{TMP / "orr_1415_long.csv"}', delim=',', quote='"', escape='"', all_varchar=true, header=true);

CREATE OR REPLACE TABLE orr_3130a_annual AS
SELECT
  station_name,
  CASE
    WHEN time_period LIKE 'Apr 2023%' THEN 2023
    WHEN time_period LIKE 'Apr 2024%' THEN 2024
    WHEN time_period LIKE 'Apr 2025%' THEN 2025
    WHEN time_period LIKE 'Apr 2026%' THEN 2026
    ELSE NULL
  END AS year_start,
  SUM(TRY_CAST(scheduled_stops AS DOUBLE)) AS scheduled_stops,
  SUM(TRY_CAST(recorded_station_stops AS DOUBLE)) AS recorded_stops,
  ROUND(AVG(TRY_CAST(time_to_3_percentage AS DOUBLE)), 2) AS pct_on_time_t3,
  ROUND(AVG(TRY_CAST(cancellations_percentage AS DOUBLE)), 2) AS pct_cancelled
FROM read_csv('{orr_3130a_csv}', delim=',', quote='"', escape='"', skip=1, header=true, nullstr='[u]')
GROUP BY station_name, year_start;

CREATE OR REPLACE TABLE bl_opening_lookup AS
SELECT
  upper(regexp_replace(bl_station_name, '[^A-Za-z0-9 ]', '', 'g')) AS norm_name,
  MIN(opening_year) AS opening_year,
  MAX(closing_year) AS closing_year,
  AVG(lon) AS bl_lon,
  AVG(lat) AS bl_lat
FROM raw_bl_stopsgb
WHERE closing_year IS NULL AND opening_year IS NOT NULL
GROUP BY norm_name;

CREATE OR REPLACE TABLE uk_rail_station_panel_1997_2026 AS
SELECT
  coalesce(p.crs_code, o.crs_code, o2.crs_code) AS crs_code,
  coalesce(p.nlc, o.nlc, o2.nlc) AS nlc_code,
  p.station_name,
  p.financial_year,
  p.year_start,
  p.entries_exits,
  p.interchanges,
  coalesce(o.region, o2.region, p.region) AS region,
  coalesce(o.la_county, o2.la_county, p.la_name) AS la_name,
  coalesce(o.la_code, o2.la_code) AS la_code,
  coalesce(o.itl2_name, o2.itl2_name) AS itl2_name,
  coalesce(o.facility_owner, o2.facility_owner) AS toc_facility_owner,
  coalesce(d.lon, o.lon, o2.lon) AS lon,
  coalesce(d.lat, o.lat, o2.lat) AS lat,
  bl.opening_year,
  perf.scheduled_stops,
  perf.pct_on_time_t3,
  perf.pct_cancelled
FROM orr_1415_long p
LEFT JOIN raw_orr_6329 o
  ON p.crs_code = o.crs_code
LEFT JOIN raw_orr_6329 o2
  ON p.crs_code IS NULL AND lower(p.station_name) = lower(o2.station_name)
LEFT JOIN raw_davwheat d
  ON coalesce(p.crs_code, o.crs_code, o2.crs_code) = d.crsCode
LEFT JOIN orr_3130a_annual perf
  ON lower(p.station_name) = lower(perf.station_name) AND p.year_start = perf.year_start
LEFT JOIN bl_opening_lookup bl
  ON upper(regexp_replace(p.station_name, '[^A-Za-z0-9 ]', '', 'g')) = bl.norm_name;

COPY (
  SELECT * FROM uk_rail_station_panel_1997_2026
  ORDER BY station_name, year_start
) TO '{PUB / "uk_rail_station_panel_1997_2026.parquet"}' (FORMAT PARQUET, COMPRESSION ZSTD, COMPRESSION_LEVEL 15);

-- Dataset 3: uk_public_transport_longitudinal_1950_2026
CREATE OR REPLACE TABLE uk_public_transport_longitudinal_1950_2026 AS
SELECT
  geography, mode, metric, unit, period_type, period,
  TRY_CAST(year_start AS INTEGER) AS year_start,
  TRY_CAST(value AS DOUBLE) AS value,
  source_org, source_table
FROM read_csv('{TMP / "longitudinal_all.csv"}', delim=',', quote='"', escape='"', header=true);

COPY (
  SELECT * FROM uk_public_transport_longitudinal_1950_2026
  ORDER BY source_org, mode, year_start, period
) TO '{PUB / "uk_public_transport_longitudinal_1950_2026.parquet"}' (FORMAT PARQUET, COMPRESSION ZSTD, COMPRESSION_LEVEL 15);

-- Dataset 5: london_multimodal_demand_2007_2026
CREATE OR REPLACE TABLE tfl_annual_station_counts AS
SELECT
  TRY_CAST(year AS INTEGER) AS year,
  mode,
  nlc,
  nullif(station_code, 'NA') AS station_code,
  station_name,
  nullif(borough, 'NA') AS borough,
  TRY_CAST(annual_entries_exits AS DOUBLE) AS annual_entries_exits,
  source
FROM read_csv('{tfl_counts_csv}', delim=',', quote='"', escape='"', header=true);

CREATE OR REPLACE TABLE tfl_daily_footfall_annualised AS
SELECT
  TRY_CAST(substr(CAST(TravelDate AS VARCHAR), 1, 4) AS INTEGER) AS year,
  'TAPS' AS mode,
  NULL AS nlc,
  NULL AS station_code,
  Station AS station_name,
  NULL AS borough,
  SUM(TRY_CAST(EntryTapCount AS DOUBLE) + TRY_CAST(ExitTapCount AS DOUBLE)) AS annual_entries_exits,
  'tfl_s3_network_demand_daily_rollup' AS source
FROM read_csv('{tfl_footfall_glob}', delim=',', quote='"', escape='"', header=true, union_by_name=true)
GROUP BY year, Station;

CREATE OR REPLACE TABLE london_multimodal_demand_2007_2026 AS
SELECT *, 'annual_station_count' AS granularity FROM tfl_annual_station_counts
UNION ALL
SELECT *, 'daily_tap_rollup' AS granularity FROM tfl_daily_footfall_annualised;

COPY (
  SELECT * FROM london_multimodal_demand_2007_2026
  ORDER BY granularity, year, station_name
) TO '{PUB / "london_multimodal_demand_2007_2026.parquet"}' (FORMAT PARQUET, COMPRESSION ZSTD, COMPRESSION_LEVEL 15);
"""

run_duckdb(sql_build, db_path=db_path)

# ==============================================================================
# 3. Convert Key GTFS Snapshots (2024-2026) -> GTFS-Parquet + Derive Stop Service Frequency Panel
# ==============================================================================
print("[3/5] Converting historical & current GTFS feeds to ZSTD-15 GTFS-Parquet and computing stop service frequency panel...")

gtfs_targets = {}
bods_2026 = sorted((BRONZE / "bods").glob("bods_gtfs_*.zip"))
if bods_2026:
    gtfs_targets["bods_all_2026_12"] = bods_2026[-1]
if (BRONZE / "gtfs/travelwhiz/gb-nationalrail.gtfs.zip").exists():
    gtfs_targets["travelwhiz_rail_2026_12"] = BRONZE / "gtfs/travelwhiz/gb-nationalrail.gtfs.zip"
if (BRONZE / "gtfs/travelwhiz/uk-coach.gtfs.zip").exists():
    gtfs_targets["travelwhiz_coach_2026_12"] = BRONZE / "gtfs/travelwhiz/uk-coach.gtfs.zip"
if (BRONZE / "tfgm/TfGMgtfsnew.zip").exists():
    gtfs_targets["tfgm_2026_12"] = BRONZE / "tfgm/TfGMgtfsnew.zip"

for zp in sorted((BRONZE / "zenodo/15459184").glob("*.zip")):
    m = re.search(r"(\d{8})", zp.name)
    tag = f"bods_{m.group(1)[:4]}_{m.group(1)[4:6]}" if m else zp.stem
    gtfs_targets[tag] = zp

for zp in sorted((BRONZE / "zenodo/19889312").glob("*.zip")):
    if "itm_all_gtfs_20250903" in zp.name:
        gtfs_targets["bods_2025_09_03_scheduled"] = zp
    elif "england_20250903" in zp.name:
        gtfs_targets["bods_2025_09_03_avl_observed"] = zp

# Reuse benchmarked folders if names match, otherwise call uk_gtfs_to_parquet via Rscript
r_convert_lines = ["pkgload::load_all('.', quiet = TRUE)"]
for name, zp in gtfs_targets.items():
    dest = SILVER / "gtfs_parquet" / name
    # Symlink or point to already-converted benchmark dirs to avoid duplicating work
    if name == "bods_all_2026_12" and (SILVER / "gtfs_parquet/bods_all/gtfs_metadata.json").exists():
        gtfs_targets[name] = SILVER / "gtfs_parquet/bods_all"
        continue
    if name == "travelwhiz_rail_2026_12" and (SILVER / "gtfs_parquet/travelwhiz_rail/gtfs_metadata.json").exists():
        gtfs_targets[name] = SILVER / "gtfs_parquet/travelwhiz_rail"
        continue
    if name == "tfgm_2026_12" and (SILVER / "gtfs_parquet/tfgm/gtfs_metadata.json").exists():
        gtfs_targets[name] = SILVER / "gtfs_parquet/tfgm"
        continue
    r_convert_lines.append(
        f'uk_gtfs_to_parquet("{zp}", "{dest}", compression = "zstd", compression_level = 15L, integer_times = TRUE, overwrite = FALSE)'
    )
    gtfs_targets[name] = dest

if len(r_convert_lines) > 1:
    with tempfile.NamedTemporaryFile("w", suffix=".R", delete=False) as rf:
        rf.write("\n".join(r_convert_lines) + "\n")
        r_path = rf.name
    try:
        subprocess.run(["Rscript", r_path], check=True)
    finally:
        os.unlink(r_path)

# Compute stop-level weekday frequency panel across BODS / Bus snapshots (2024-2026)
# Compute stop-level single-reference-Wednesday frequency panel across BODS / Bus / Rail snapshots (2024-2026)
REF_WED_MAP = {
    "bods_all_2026_12": "20261202",
    "travelwhiz_rail_2026_12": "20261202",
    "travelwhiz_coach_2026_12": "20261202",
    "tfgm_2026_12": "20261202",
    "bods_2024_05": "20240605",
    "bods_2024_08": "20240904",
    "bods_2024_11": "20241204",
    "bods_2025_09_03_scheduled": "20250903",
    "bods_2025_09_03_avl_observed": "20250903",
}

freq_queries = []
for snap_name, pdir in gtfs_targets.items():
    if not isinstance(pdir, Path):
        pdir = Path(pdir)
    if not (pdir / "stop_times.parquet").exists() or not (pdir / "trips.parquet").exists():
        continue
    cal_pq = pdir / "calendar.parquet"
    cal_dates_pq = pdir / "calendar_dates.parquet"
    ref_d = REF_WED_MAP.get(snap_name)

    if cal_pq.exists() and ref_d:
        # Verify ref_d falls in calendar window; if not, pick first Wednesday >= MIN(start_date)
        bounds = run_duckdb(f"SELECT MIN(start_date), MAX(end_date) FROM read_parquet('{cal_pq}');").strip().split("|")
        if len(bounds) == 2 and (ref_d < bounds[0] or ref_d > bounds[1]):
            ref_d = run_duckdb(f"""
                SELECT strftime(d, '%Y%m%d') FROM (
                  SELECT strptime(MIN(start_date), '%Y%m%d') + INTERVAL (i) DAY AS d
                  FROM read_parquet('{cal_pq}'), range(0, 7) t(i)
                ) WHERE isodow(d) = 3 LIMIT 1;
            """).strip() or ref_d

        base_cte = f"""
        SELECT service_id FROM read_parquet('{cal_pq}')
        WHERE wednesday = '1' AND start_date <= '{ref_d}' AND end_date >= '{ref_d}'"""
        if cal_dates_pq.exists():
            svc_cte = f"""
            wd_services AS (
              ({base_cte}
               EXCEPT
               SELECT service_id FROM read_parquet('{cal_dates_pq}') WHERE date = '{ref_d}' AND exception_type = '2')
              UNION
              SELECT service_id FROM read_parquet('{cal_dates_pq}') WHERE date = '{ref_d}' AND exception_type = '1'
            )"""
        else:
            svc_cte = f"wd_services AS ({base_cte})"
    elif cal_dates_pq.exists() and ref_d:
        svc_cte = f"""
        wd_services AS (
          SELECT DISTINCT service_id FROM read_parquet('{cal_dates_pq}')
          WHERE date = '{ref_d}' AND exception_type = '1'
        )"""
    elif cal_pq.exists():
        svc_cte = f"""
        wd_services AS (
          SELECT DISTINCT service_id FROM read_parquet('{cal_pq}')
          WHERE wednesday = '1'
        )"""
    else:
        svc_cte = f"wd_services AS (SELECT DISTINCT service_id FROM read_parquet('{pdir / 'trips.parquet'}'))"

    stops_pq = pdir / "stops.parquet"
    stops_join = f"LEFT JOIN read_parquet('{stops_pq}') gs ON st.stop_id = gs.stop_id" if stops_pq.exists() else ""
    stops_sel = "any_value(gs.stop_name) AS gs_stop_name, any_value(gs.stop_lon) AS gs_lon, any_value(gs.stop_lat) AS gs_lat," if stops_pq.exists() else "NULL::VARCHAR AS gs_stop_name, NULL::DOUBLE AS gs_lon, NULL::DOUBLE AS gs_lat,"

    freq_queries.append(f"""
    SELECT
      '{snap_name}' AS snapshot,
      '{ref_d or "all"}' AS reference_date,
      st.stop_id AS atco_code,
      {stops_sel}
      COUNT(*) AS total_weekday_departures,
      COUNT(*) FILTER (WHERE st.departure_time_sec >= 25200 AND st.departure_time_sec < 36000) AS am_peak_07_10,
      COUNT(*) FILTER (WHERE st.departure_time_sec >= 36000 AND st.departure_time_sec < 57600) AS interpeak_10_16,
      COUNT(*) FILTER (WHERE st.departure_time_sec >= 57600 AND st.departure_time_sec < 68400) AS pm_peak_16_19,
      COUNT(*) FILTER (WHERE st.departure_time_sec >= 68400 AND st.departure_time_sec < 82800) AS evening_19_23,
      COUNT(DISTINCT t.route_id) AS distinct_routes
    FROM read_parquet('{pdir / "stop_times.parquet"}') st
    JOIN read_parquet('{pdir / "trips.parquet"}') t ON st.trip_id = t.trip_id
    {stops_join}
    WHERE t.service_id IN (SELECT service_id FROM (WITH {svc_cte} SELECT service_id FROM wd_services))
    GROUP BY st.stop_id
    """)

if freq_queries:
    union_sql = "\nUNION ALL\n".join(freq_queries)
    sql_freq = f"""
    CREATE OR REPLACE TABLE gb_stop_service_frequency_2024_2026 AS
    SELECT
      f.snapshot,
      f.reference_date,
      f.atco_code,
      coalesce(s.stop_name, f.gs_stop_name) AS stop_name,
      s.stop_mode,
      s.locality_name,
      s.la_name,
      s.la_code,
      coalesce(s.lon, f.gs_lon) AS lon,
      coalesce(s.lat, f.gs_lat) AS lat,
      f.total_weekday_departures,
      f.am_peak_07_10,
      f.interpeak_10_16,
      f.pm_peak_16_19,
      f.evening_19_23,
      f.distinct_routes
    FROM ({union_sql}) f
    LEFT JOIN gb_stops_master s ON f.atco_code = s.atco_code;

    COPY (
      SELECT * FROM gb_stop_service_frequency_2024_2026
      ORDER BY snapshot, atco_code
    ) TO '{PUB / "gb_stop_service_frequency_2024_2026.parquet"}' (FORMAT PARQUET, COMPRESSION ZSTD, COMPRESSION_LEVEL 15);
    """
    run_duckdb(sql_freq, db_path=db_path)

# ==============================================================================
# 4. Validate all Publication Datasets & Generate Metadata Reports
# ==============================================================================
print("[4/5] Validating publication datasets and generating DATA_DICTIONARY.md & INTEGRATION_REPORT.md...")

pub_tables = [
    "gb_stops_master",
    "uk_rail_station_panel_1997_2026",
    "uk_public_transport_longitudinal_1950_2026",
    "gb_stop_service_frequency_2024_2026",
    "london_multimodal_demand_2007_2026",
]

stats_lines = []
dict_lines = [
    "# UK Transit Silver Medallion Data Dictionary",
    "",
    f"Database: `{db_path}` | Publication directory: `{PUB}`",
    "",
]

for tbl in pub_tables:
    pq = PUB / f"{tbl}.parquet"
    if not pq.exists():
        continue
    sz_mb = round(pq.stat().st_size / 1024**2, 2)
    cnt = run_duckdb(f"SELECT COUNT(*) FROM read_parquet('{pq}');").strip()
    desc = run_duckdb(f"DESCRIBE SELECT * FROM read_parquet('{pq}');")
    stats_lines.append((tbl, int(cnt), sz_mb))
    dict_lines.append(f"## `{tbl}.parquet` ({int(cnt):,} rows, {sz_mb:.2f} MB)")
    dict_lines.append("")
    dict_lines.append("| Column | DuckDB Type |")
    dict_lines.append("|---|---|")
    for line in desc.strip().splitlines():
        parts = line.split("|")
        if len(parts) >= 2:
            dict_lines.append(f"| `{parts[0]}` | `{parts[1]}` |")
    dict_lines.append("")

# Specific cross-source validation checks
val_checks = run_duckdb(f"""
SELECT 'stops_total|' || COUNT(*) || '|with_coords|' || COUNT(*) FILTER (WHERE lon BETWEEN -12 AND 3 AND lat BETWEEN 49 AND 62) FROM read_parquet('{PUB / "gb_stops_master.parquet"}');
SELECT 'rail_panel_years|' || MIN(year_start) || '-' || MAX(year_start) || '|stations|' || COUNT(DISTINCT station_name) || '|with_perf|' || COUNT(*) FILTER (WHERE pct_on_time_t3 IS NOT NULL) FROM read_parquet('{PUB / "uk_rail_station_panel_1997_2026.parquet"}');
SELECT 'longitudinal_years|' || MIN(year_start) || '-' || MAX(year_start) || '|sources|' || COUNT(DISTINCT source_org) FROM read_parquet('{PUB / "uk_public_transport_longitudinal_1950_2026.parquet"}');
SELECT 'freq_snapshots|' || string_agg(DISTINCT snapshot, ',') || '|matched_stops|' || ROUND(100.0 * COUNT(*) FILTER (WHERE lon IS NOT NULL) / COUNT(*), 1) || '%' FROM read_parquet('{PUB / "gb_stop_service_frequency_2024_2026.parquet"}');
SELECT 'london_years|' || MIN(year) || '-' || MAX(year) || '|stations|' || COUNT(DISTINCT station_name) FROM read_parquet('{PUB / "london_multimodal_demand_2007_2026.parquet"}');
""")

(PUB / "DATA_DICTIONARY.md").write_text("\n".join(dict_lines))

rep_lines = [
    "# Multi-Source Integration & Validation Report",
    "",
    f"DuckDB database: `{db_path}` ({round(db_path.stat().st_size / 1024**2, 2)} MB)",
    "",
    "## Publication-Ready Datasets",
    "",
    "| Dataset (`*.parquet`) | Rows | Size (MB) |",
    "|---|---:|---:|",
]
for tbl, cnt, sz_mb in stats_lines:
    rep_lines.append(f"| `{tbl}.parquet` | {cnt:,} | {sz_mb:.2f} |")
rep_lines.extend(["", "## Validation Checks", "", "```text", val_checks.strip(), "```"])
(PUB / "INTEGRATION_REPORT.md").write_text("\n".join(rep_lines))

print("\n".join(rep_lines))
print("[5/5] Done!")
