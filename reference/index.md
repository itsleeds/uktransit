# Package index

## Data Directory & Archiving Utilities

Manage Bronze/Silver archive directories, manifest logs, disk usage, and
HTTP download helpers.

- [`uk_get_data_directory()`](https://itsleeds.github.io/uktransit/reference/uk_get_data_directory.md)
  : Get the uktransit Data Download Directory
- [`uk_set_data_directory()`](https://itsleeds.github.io/uktransit/reference/uk_set_data_directory.md)
  : Set the uktransit Data Download Directory
- [`uk_get_parquet_directory()`](https://itsleeds.github.io/uktransit/reference/uk_get_parquet_directory.md)
  : Get the uktransit Parquet / Silver Directory
- [`uk_set_parquet_directory()`](https://itsleeds.github.io/uktransit/reference/uk_set_parquet_directory.md)
  : Set the uktransit Parquet / Silver Directory
- [`uk_download_file()`](https://itsleeds.github.io/uktransit/reference/uk_download_file.md)
  : Download a File with Retries, Atomic Writes, and Optional ZIP
  Validation
- [`uk_manifest_log()`](https://itsleeds.github.io/uktransit/reference/uk_manifest_log.md)
  : Append a Download Event to MANIFEST.tsv
- [`uk_disk_usage_gb()`](https://itsleeds.github.io/uktransit/reference/uk_disk_usage_gb.md)
  : Compute Total Disk Usage in GB Under the Data Directory
- [`uk_user_agent()`](https://itsleeds.github.io/uktransit/reference/uk_user_agent.md)
  : Default User-Agent for uktransit Requests

## Reference & Stop Datasets (NaPTAN, NPTG, NOC)

GB stop locations (NaPTAN), locality gazetteer (NPTG), and Traveline
National Operator Codes (NOC).

- [`uk_naptan_download()`](https://itsleeds.github.io/uktransit/reference/uk_naptan_download.md)
  : Download NaPTAN Stop Locations
- [`uk_nptg_download()`](https://itsleeds.github.io/uktransit/reference/uk_nptg_download.md)
  : Download National Public Transport Gazetteer (NPTG)
- [`uk_noc_download()`](https://itsleeds.github.io/uktransit/reference/uk_noc_download.md)
  : Download National Operator Codes (NOC) Database
- [`uk_noc_summary()`](https://itsleeds.github.io/uktransit/reference/uk_noc_summary.md)
  : Inspect NOC XML Metadata and Table Counts

## Bus Open Data Service (BODS)

Public bulk TransXChange, GTFS, NeTEx fares, SIRI-SX disruptions,
national coach data, data catalogue, and authenticated BODS REST API v1.

- [`uk_bods_bulk_info()`](https://itsleeds.github.io/uktransit/reference/uk_bods_bulk_info.md)
  : Inspect BODS Unauthenticated Bulk Archive Metadata
- [`uk_bods_download_bulk()`](https://itsleeds.github.io/uktransit/reference/uk_bods_download_bulk.md)
  : Download a Public BODS Bulk Archive
- [`uk_bods_gtfs_regions()`](https://itsleeds.github.io/uktransit/reference/uk_bods_gtfs_regions.md)
  : List Available BODS Regional GTFS Feed Identifiers
- [`uk_bods_download_gtfs()`](https://itsleeds.github.io/uktransit/reference/uk_bods_download_gtfs.md)
  : Download a BODS Regional or National GTFS Archive
- [`uk_bods_api_get()`](https://itsleeds.github.io/uktransit/reference/uk_bods_api_get.md)
  : Query the Authenticated BODS REST API v1

## Official National Statistics (DfT GOV.UK & ORR)

Department for Transport (DfT) statistical series via GOV.UK and Office
of Rail and Road (ORR) static tables and OpenAPI.

- [`uk_dft_slugs()`](https://itsleeds.github.io/uktransit/reference/uk_dft_slugs.md)
  : Verified GOV.UK Content API Slugs for DfT Public Transport Datasets
- [`uk_govuk_list_attachments()`](https://itsleeds.github.io/uktransit/reference/uk_govuk_list_attachments.md)
  : List Downloadable Attachments for a GOV.UK Statistical Dataset
- [`uk_govuk_download()`](https://itsleeds.github.io/uktransit/reference/uk_govuk_download.md)
  : Download Attachments from a GOV.UK Statistical Dataset
- [`uk_orr_list_tables()`](https://itsleeds.github.io/uktransit/reference/uk_orr_list_tables.md)
  : List Static Statistical Tables on the ORR Data Portal
- [`uk_orr_resolve_table_files()`](https://itsleeds.github.io/uktransit/reference/uk_orr_resolve_table_files.md)
  : Resolve Downloadable File URLs from an ORR Table Page
- [`uk_orr_download_table()`](https://itsleeds.github.io/uktransit/reference/uk_orr_download_table.md)
  : Download Static Statistical Table(s) from the ORR Data Portal
- [`uk_orr_api_list()`](https://itsleeds.github.io/uktransit/reference/uk_orr_api_list.md)
  : List Periodic Tables Available in the ORR Data API
- [`uk_orr_api_download()`](https://itsleeds.github.io/uktransit/reference/uk_orr_api_download.md)
  : Download a Periodic Table from the ORR Data API

## London & City-Regions (TfL & TfGM)

Transport for London (TfL) S3 buckets, Syndication, London Datastore,
and Transport for Greater Manchester (TfGM / GMAL).

- [`uk_tfl_s3_list()`](https://itsleeds.github.io/uktransit/reference/uk_tfl_s3_list.md)
  : List Objects in a Public TfL Open Data S3 Bucket
- [`uk_tfl_s3_download()`](https://itsleeds.github.io/uktransit/reference/uk_tfl_s3_download.md)
  : Download Files from a Public TfL S3 Bucket
- [`uk_tfl_syndication_download()`](https://itsleeds.github.io/uktransit/reference/uk_tfl_syndication_download.md)
  : Download TfL Syndication Timetable and Bus Stop Feeds
- [`uk_london_datastore_resources()`](https://itsleeds.github.io/uktransit/reference/uk_london_datastore_resources.md)
  : List Resources in a London Datastore Package
- [`uk_london_datastore_download()`](https://itsleeds.github.io/uktransit/reference/uk_london_datastore_download.md)
  : Download Resources from a London Datastore Package
- [`uk_tfgm_download()`](https://itsleeds.github.io/uktransit/reference/uk_tfgm_download.md)
  : Download TfGM (Greater Manchester) Open Data Feeds
- [`uk_tfgm_gmal_archive()`](https://itsleeds.github.io/uktransit/reference/uk_tfgm_gmal_archive.md)
  : Download TfGM Greater Manchester Accessibility Levels (GMAL)
  Historical Archive

## Devolved Nations (Scotland, Wales, Northern Ireland)

Transport Scotland STS, StatsWales REST API, NISRA PxStat, and
optional/experimental OpenDataNI Translink feeds.

- [`uk_scotland_sts_list()`](https://itsleeds.github.io/uktransit/reference/uk_scotland_sts_list.md)
  : List Scottish Transport Statistics Workbooks on transport.gov.scot
- [`uk_scotland_sts_download()`](https://itsleeds.github.io/uktransit/reference/uk_scotland_sts_download.md)
  : Download Scottish Transport Statistics Workbooks
- [`uk_statswales_download()`](https://itsleeds.github.io/uktransit/reference/uk_statswales_download.md)
  : Download a Dataset from the StatsWales REST API v1
- [`uk_nisra_download()`](https://itsleeds.github.io/uktransit/reference/uk_nisra_download.md)
  : Download a Dataset from the NISRA PxStat Open API
- [`uk_ni_search_packages()`](https://itsleeds.github.io/uktransit/reference/uk_ni_search_packages.md)
  : Search OpenDataNI CKAN Packages (Experimental)
- [`uk_ni_list_resources()`](https://itsleeds.github.io/uktransit/reference/uk_ni_list_resources.md)
  : List Translink (Northern Ireland) Open Data Resources (Experimental)
- [`uk_ni_download_package()`](https://itsleeds.github.io/uktransit/reference/uk_ni_download_package.md)
  : Download Resources for an OpenDataNI CKAN Package (Experimental)
- [`uk_ni_download_timetables()`](https://itsleeds.github.io/uktransit/reference/uk_ni_download_timetables.md)
  : Download Latest Translink Timetable ZIP Archives (Experimental)

## Historical & Academic Archives

National Public Transport Data Repository (NPTDR 2004-2011), UK
Government Web Archive, Zenodo, and Open Innovations BODS archive.

- [`uk_nptdr_download()`](https://itsleeds.github.io/uktransit/reference/uk_nptdr_download.md)
  : Download NPTDR Historical National Timetable Archives (2004–2011)
- [`uk_ukgwa_mementos()`](https://itsleeds.github.io/uktransit/reference/uk_ukgwa_mementos.md)
  : List UK Government Web Archive (UKGWA) Mementos for a URL
- [`uk_zenodo_files()`](https://itsleeds.github.io/uktransit/reference/uk_zenodo_files.md)
  : List Files Attached to a Zenodo Record
- [`uk_zenodo_download()`](https://itsleeds.github.io/uktransit/reference/uk_zenodo_download.md)
  : Download Files from a Zenodo Record
- [`uk_datalibrary_bods_download()`](https://itsleeds.github.io/uktransit/reference/uk_datalibrary_bods_download.md)
  : Download Daily BODS Archives from Open Innovations Data Library

## Authenticated Feeds (TNDS & National Rail)

Traveline National Dataset (TNDS) FTP and National Rail Data Portal
(NRDP) timetable and fare feeds.

- [`uk_tnds_list()`](https://itsleeds.github.io/uktransit/reference/uk_tnds_list.md)
  : List Files on the Traveline National Dataset (TNDS) FTP Server
- [`uk_tnds_download()`](https://itsleeds.github.io/uktransit/reference/uk_tnds_download.md)
  : Download a Regional Archive from the TNDS FTP Server
- [`uk_rail_authenticate()`](https://itsleeds.github.io/uktransit/reference/uk_rail_authenticate.md)
  : Authenticate with the National Rail Data Portal (NRDP)
- [`uk_rail_download()`](https://itsleeds.github.io/uktransit/reference/uk_rail_download.md)
  : Download Static Timetable or Fares Archive from National Rail Data
  Portal

## Binary GTFS-Parquet & DuckDB Utilities

Lossless, ZSTD-compressed GTFS-to-Parquet conversion and DuckDB CLI
integration.

- [`uk_duckdb_bin()`](https://itsleeds.github.io/uktransit/reference/uk_duckdb_bin.md)
  : Locate the DuckDB CLI Binary
- [`uk_gtfs_to_parquet()`](https://itsleeds.github.io/uktransit/reference/uk_gtfs_to_parquet.md)
  : Convert a Standard GTFS ZIP Archive to Sorted GTFS-Parquet
- [`uk_parquet_to_gtfs()`](https://itsleeds.github.io/uktransit/reference/uk_parquet_to_gtfs.md)
  : Reconstruct a Standard GTFS ZIP Archive from GTFS-Parquet
