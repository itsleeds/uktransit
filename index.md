# uktransit

Programmatic access, archiving, and high-compression binary conversion
for UK public transport timetable, reference, and longitudinal
statistical datasets, developed as part of the **SCRAPE** (Systematic
Collection and Research of APIs for Public Evidence) project.

![UK Public Transport Stops and 75-Year Ridership Trends via
uktransit](reference/figures/uktransit-overview.png)

UK Public Transport Stops and 75-Year Ridership Trends via uktransit

*Unified stop registry (451,564 GB & NI stops) and 75-year Great Britain
passenger ridership trends (1950–2025/26) built from the `uktransit`
Silver DuckDB archive via `inst/scripts/make_website_figures.R`.*

## Data Directory Configuration (`stats19` Convention)

Following the [`stats19`](https://docs.ropensci.org/stats19/) package
pattern, `uktransit` stores downloads in a configurable persistent
directory controlled by environment variables (typically set in
`~/.Renviron`), falling back to
[`tempdir()`](https://rdrr.io/r/base/tempfile.html) when unset:

- `UKTRANSIT_DATA_DIRECTORY`: Bronze raw archive root (read/set via
  [`uk_get_data_directory()`](https://itsleeds.github.io/uktransit/reference/uk_get_data_directory.md)
  and
  [`uk_set_data_directory()`](https://itsleeds.github.io/uktransit/reference/uk_set_data_directory.md)).
- `UKTRANSIT_PARQUET_DIRECTORY`: Silver Parquet / DuckDB root (read/set
  via
  [`uk_get_parquet_directory()`](https://itsleeds.github.io/uktransit/reference/uk_get_parquet_directory.md)
  and
  [`uk_set_parquet_directory()`](https://itsleeds.github.io/uktransit/reference/uk_set_parquet_directory.md)).

``` r

# Inspect or set paths for the current session
uk_get_data_directory("naptan")
uk_set_data_directory("/data/bronze/uktransit")
uk_set_parquet_directory("/data/silver/uktransit")
```

## Supported Data Sources

### Unauthenticated Open Feeds & Longitudinal Archives

- **NaPTAN & NPTG**
  ([`uk_naptan_download()`](https://itsleeds.github.io/uktransit/reference/uk_naptan_download.md),
  [`uk_nptg_download()`](https://itsleeds.github.io/uktransit/reference/uk_nptg_download.md)):
  GB stop locations and localities gazetteer.
- **NOC**
  ([`uk_noc_download()`](https://itsleeds.github.io/uktransit/reference/uk_noc_download.md),
  [`uk_noc_summary()`](https://itsleeds.github.io/uktransit/reference/uk_noc_summary.md)):
  Traveline National Operator Codes XML database.
- **BODS**
  ([`uk_bods_bulk_info()`](https://itsleeds.github.io/uktransit/reference/uk_bods_bulk_info.md),
  [`uk_bods_download_bulk()`](https://itsleeds.github.io/uktransit/reference/uk_bods_download_bulk.md),
  [`uk_bods_download_gtfs()`](https://itsleeds.github.io/uktransit/reference/uk_bods_download_gtfs.md)):
  public bulk TransXChange, GTFS (national & regional), national coach
  (in TransXChange and ATCO-CIF), NeTEx fares, SIRI-SX disruptions,
  SIRI-VM, GTFS-RT feeds, and BODS data catalogue downloads.
- **DfT Official Statistics via GOV.UK Content API**
  ([`uk_dft_slugs()`](https://itsleeds.github.io/uktransit/reference/uk_dft_slugs.md),
  [`uk_govuk_list_attachments()`](https://itsleeds.github.io/uktransit/reference/uk_govuk_list_attachments.md),
  [`uk_govuk_download()`](https://itsleeds.github.io/uktransit/reference/uk_govuk_download.md)):
  `BUS01`–`BUS11` (from 1950), `LRT` (from 1983/84), `TSGB` (from
  1950/52), `RAI01`–`RAI02` (from 1900), `NTS`, `JTS`, `Connectivity`,
  and `SPAS` domestic ferries.
- **ORR Data Portal & OpenAPI v1**
  ([`uk_orr_list_tables()`](https://itsleeds.github.io/uktransit/reference/uk_orr_list_tables.md),
  [`uk_orr_download_table()`](https://itsleeds.github.io/uktransit/reference/uk_orr_download_table.md),
  [`uk_orr_api_list()`](https://itsleeds.github.io/uktransit/reference/uk_orr_api_list.md),
  [`uk_orr_api_download()`](https://itsleeds.github.io/uktransit/reference/uk_orr_api_download.md)):
  119 static tables (patronage from 1872, station usage from 1997–98,
  LA-to-LA OD matrix, fares, finance, infrastructure) and 31 periodic
  API tables (station-level punctuality and delay causes).
- **TfL & London Datastore**
  ([`uk_tfl_s3_list()`](https://itsleeds.github.io/uktransit/reference/uk_tfl_s3_list.md),
  [`uk_tfl_s3_download()`](https://itsleeds.github.io/uktransit/reference/uk_tfl_s3_download.md),
  [`uk_london_datastore_resources()`](https://itsleeds.github.io/uktransit/reference/uk_london_datastore_resources.md),
  [`uk_london_datastore_download()`](https://itsleeds.github.io/uktransit/reference/uk_london_datastore_download.md),
  [`uk_tfl_syndication_download()`](https://itsleeds.github.io/uktransit/reference/uk_tfl_syndication_download.md)):
  `NUMBAT` (2016–2025), `BUSTO` (2023–2026), daily `StationFootfall`
  (2019–2026), `Annual Station Counts` (2007–2025), `RODS`, London
  Datastore packages, and TfL Journey Planner timetables.
- **Devolved Nations & City-Regions**: Transport Scotland *Scottish
  Transport Statistics*
  ([`uk_scotland_sts_list()`](https://itsleeds.github.io/uktransit/reference/uk_scotland_sts_list.md),
  [`uk_scotland_sts_download()`](https://itsleeds.github.io/uktransit/reference/uk_scotland_sts_download.md)),
  StatsWales REST API v1
  ([`uk_statswales_download()`](https://itsleeds.github.io/uktransit/reference/uk_statswales_download.md)),
  NISRA PxStat API
  ([`uk_nisra_download()`](https://itsleeds.github.io/uktransit/reference/uk_nisra_download.md)),
  and TfGM + GMAL 2014–2026 archive
  ([`uk_tfgm_download()`](https://itsleeds.github.io/uktransit/reference/uk_tfgm_download.md),
  [`uk_tfgm_gmal_archive()`](https://itsleeds.github.io/uktransit/reference/uk_tfgm_gmal_archive.md)).
- **Historical & Academic Archives**: **NPTDR 2004–2011**
  ([`uk_nptdr_download()`](https://itsleeds.github.io/uktransit/reference/uk_nptdr_download.md)),
  UK Government Web Archive mementos
  ([`uk_ukgwa_mementos()`](https://itsleeds.github.io/uktransit/reference/uk_ukgwa_mementos.md)),
  Zenodo deposits
  ([`uk_zenodo_files()`](https://itsleeds.github.io/uktransit/reference/uk_zenodo_files.md),
  [`uk_zenodo_download()`](https://itsleeds.github.io/uktransit/reference/uk_zenodo_download.md)),
  and Open Innovations daily BODS archive
  ([`uk_datalibrary_bods_download()`](https://itsleeds.github.io/uktransit/reference/uk_datalibrary_bods_download.md)).

### Optional / Experimental Feeds

- **Northern Ireland (Translink / OpenDataNI, experimental)**
  ([`uk_ni_search_packages()`](https://itsleeds.github.io/uktransit/reference/uk_ni_search_packages.md),
  [`uk_ni_list_resources()`](https://itsleeds.github.io/uktransit/reference/uk_ni_list_resources.md),
  [`uk_ni_download_package()`](https://itsleeds.github.io/uktransit/reference/uk_ni_download_package.md),
  [`uk_ni_download_timetables()`](https://itsleeds.github.io/uktransit/reference/uk_ni_download_timetables.md)):
  optional support for OpenDataNI CKAN stop and timetable feeds.
  Upstream Translink timetable ZIP hosts may enforce Cloudflare WAF /
  HTTP 403 checks on automated clients, and feed filenames/update
  schedules vary.

### Credential-Authenticated Feeds (Optional `.Renviron`)

- **BODS REST API v1**
  ([`uk_bods_api_get()`](https://itsleeds.github.io/uktransit/reference/uk_bods_api_get.md),
  `BODS_API_KEY`)
- **TNDS FTP**
  ([`uk_tnds_list()`](https://itsleeds.github.io/uktransit/reference/uk_tnds_list.md),
  [`uk_tnds_download()`](https://itsleeds.github.io/uktransit/reference/uk_tnds_download.md),
  `TNDS_USER`, `TNDS_PASS`)
- **National Rail Data Portal**
  ([`uk_rail_authenticate()`](https://itsleeds.github.io/uktransit/reference/uk_rail_authenticate.md),
  [`uk_rail_download()`](https://itsleeds.github.io/uktransit/reference/uk_rail_download.md),
  `NRDP_USER`, `NRDP_PASS`)

## Binary GTFS-Parquet Compression

[`uk_gtfs_to_parquet()`](https://itsleeds.github.io/uktransit/reference/uk_gtfs_to_parquet.md)
and
[`uk_parquet_to_gtfs()`](https://itsleeds.github.io/uktransit/reference/uk_parquet_to_gtfs.md)
convert GTFS `.zip` archives into sorted, ZSTD-compressed Parquet files
with `INT32` service-day seconds (`>= 24:00:00` safe) via the DuckDB
CLI, achieving ~10–13x compression vs raw CSV (~1.6–2.2x vs GTFS ZIP)
with lossless round-trip reconstruction and sub-second analytical scans.

## Relationship with `UK2GTFS`

`uktransit` handles **data discovery, authentication, downloading,
archiving, and Parquet conversion** with a lightweight dependency
footprint. It lists [`UK2GTFS`](https://github.com/itsleeds/UK2GTFS) in
`Suggests` so archiving servers stay lean while optional conversion
helpers can hand downloaded snapshots directly to `UK2GTFS`.
