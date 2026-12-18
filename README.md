# uktransit

Programmatic access, archiving, and high-compression binary conversion for UK public transport timetable, reference, and longitudinal statistical datasets, developed as part of the **SCRAPE** (Systematic Collection and Research of APIs for Public Evidence) project.

![UK Public Transport Stops and 75-Year Ridership Trends via uktransit](man/figures/uktransit-overview.png)

*Unified stop registry (451,564 GB & NI stops) and 75-year Great Britain passenger ridership trends (1950–2025/26) built from the `uktransit` Silver DuckDB archive via `inst/scripts/make_website_figures.R`.*

## Data Directory Configuration (`stats19` Convention)

Following the [`stats19`](https://docs.ropensci.org/stats19/) package pattern, `uktransit` stores downloads in a configurable persistent directory controlled by environment variables (typically set in `~/.Renviron`), falling back to `tempdir()` when unset:

- `UKTRANSIT_DATA_DIRECTORY`: Bronze raw archive root (read/set via `uk_get_data_directory()` and `uk_set_data_directory()`).
- `UKTRANSIT_PARQUET_DIRECTORY`: Silver Parquet / DuckDB root (read/set via `uk_get_parquet_directory()` and `uk_set_parquet_directory()`).

```r
# Inspect or set paths for the current session
uk_get_data_directory("naptan")
uk_set_data_directory("/data/bronze/uktransit")
uk_set_parquet_directory("/data/silver/uktransit")
```

## Supported Data Sources

### Unauthenticated Open Feeds & Longitudinal Archives
- **NaPTAN & NPTG** (`uk_naptan_download()`, `uk_nptg_download()`): GB stop locations and localities gazetteer.
- **NOC** (`uk_noc_download()`, `uk_noc_summary()`): Traveline National Operator Codes XML database.
- **BODS** (`uk_bods_bulk_info()`, `uk_bods_download_bulk()`, `uk_bods_download_gtfs()`): public bulk TransXChange, GTFS (national & regional), national coach (in TransXChange and ATCO-CIF), NeTEx fares, SIRI-SX disruptions, SIRI-VM, GTFS-RT feeds, and BODS data catalogue downloads.
- **DfT Official Statistics via GOV.UK Content API** (`uk_dft_slugs()`, `uk_govuk_list_attachments()`, `uk_govuk_download()`): `BUS01`–`BUS11` (from 1950), `LRT` (from 1983/84), `TSGB` (from 1950/52), `RAI01`–`RAI02` (from 1900), `NTS`, `JTS`, `Connectivity`, and `SPAS` domestic ferries.
- **ORR Data Portal & OpenAPI v1** (`uk_orr_list_tables()`, `uk_orr_download_table()`, `uk_orr_api_list()`, `uk_orr_api_download()`): 119 static tables (patronage from 1872, station usage from 1997–98, LA-to-LA OD matrix, fares, finance, infrastructure) and 31 periodic API tables (station-level punctuality and delay causes).
- **TfL & London Datastore** (`uk_tfl_s3_list()`, `uk_tfl_s3_download()`, `uk_london_datastore_resources()`, `uk_london_datastore_download()`, `uk_tfl_syndication_download()`): `NUMBAT` (2016–2025), `BUSTO` (2023–2026), daily `StationFootfall` (2019–2026), `Annual Station Counts` (2007–2025), `RODS`, London Datastore packages, and TfL Journey Planner timetables.
- **Devolved Nations & City-Regions**: Transport Scotland *Scottish Transport Statistics* (`uk_scotland_sts_list()`, `uk_scotland_sts_download()`), StatsWales REST API v1 (`uk_statswales_download()`), NISRA PxStat API (`uk_nisra_download()`), and TfGM + GMAL 2014–2026 archive (`uk_tfgm_download()`, `uk_tfgm_gmal_archive()`).
- **Historical & Academic Archives**: **NPTDR 2004–2011** (`uk_nptdr_download()`), UK Government Web Archive mementos (`uk_ukgwa_mementos()`), Zenodo deposits (`uk_zenodo_files()`, `uk_zenodo_download()`), and Open Innovations daily BODS archive (`uk_datalibrary_bods_download()`).

### Optional / Experimental Feeds
- **Northern Ireland (Translink / OpenDataNI, experimental)** (`uk_ni_search_packages()`, `uk_ni_list_resources()`, `uk_ni_download_package()`, `uk_ni_download_timetables()`): optional support for OpenDataNI CKAN stop and timetable feeds. Upstream Translink timetable ZIP hosts may enforce Cloudflare WAF / HTTP 403 checks on automated clients, and feed filenames/update schedules vary.

### Credential-Authenticated Feeds (Optional `.Renviron`)
- **BODS REST API v1** (`uk_bods_api_get()`, `BODS_API_KEY`)
- **TNDS FTP** (`uk_tnds_list()`, `uk_tnds_download()`, `TNDS_USER`, `TNDS_PASS`)
- **National Rail Data Portal** (`uk_rail_authenticate()`, `uk_rail_download()`, `NRDP_USER`, `NRDP_PASS`)
- **TfWM API Portal (West Midlands)** (`uk_tfwm_download()`, `TFWM_APP_ID`, `TFWM_APP_KEY`): GTFS schedule and GTFS-RT trip updates (plain HTTP; credentials rotate in 2027).

## Binary GTFS-Parquet Compression

`uk_gtfs_to_parquet()` and `uk_parquet_to_gtfs()` convert GTFS `.zip` archives into sorted, ZSTD-compressed Parquet files with `INT32` service-day seconds (`>= 24:00:00` safe) via the DuckDB CLI, achieving ~10–13x compression vs raw CSV (~1.6–2.2x vs GTFS ZIP) with lossless round-trip reconstruction and sub-second analytical scans.

## Relationship with `UK2GTFS`

`uktransit` handles **data discovery, authentication, downloading, archiving, and Parquet conversion** with a lightweight dependency footprint. It lists [`UK2GTFS`](https://github.com/itsleeds/UK2GTFS) in `Suggests` so archiving servers stay lean while optional conversion helpers can hand downloaded snapshots directly to `UK2GTFS`.
