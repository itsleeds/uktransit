# Importing Real UK Open Transport Datasets

> *Placeholder vignette — demonstrates importing real, pinned
> open-licence datasets published via `uktransit` GitHub Releases
> (`data-2026-12-01`) alongside live API equivalents.*

## Pinned Open Sample Datasets (`data-2026-12-01`)

To keep the Git repository lightweight while providing reproducible
real-world examples, open-licence (OGL v3 / OpenDataNI) snapshots are
published on GitHub Releases:

- **Release:**
  <https://github.com/itsleeds/uktransit/releases/tag/data-2026-12-01>
- `naptan_450_2026-12-01.csv` — NaPTAN West Yorkshire (ATCO `450`,
  16,642 stops, ~4.4 MB)
- `noc_2026-12-01.xml` — Traveline NOC complete database (8 tables, ~6.1
  MB)
- `2026-12-01_nir-and-enterprise-10-sept-26.zip` — NI Railways &
  Enterprise TransXChange 2.4 (~0.11 MB)
- `bods_disruptions_2026-12-01.zip` — BODS SIRI-SX live disruptions
  snapshot (~0.24 MB)

``` r

release_base <- "https://github.com/itsleeds/uktransit/releases/download/data-2026-12-01"
```

## Example 1: NaPTAN Stops (West Yorkshire, ATCO 450)

``` r

library(uktransit)

# Live download via DfT NaPTAN v1 API:
# naptan_file <- uk_naptan_download(atco_area_codes = "450", format = "csv")

# Or pinned release snapshot:
naptan_file <- file.path(tempdir(), "naptan_450_2026-12-01.csv")
utils::download.file(
  file.path(release_base, "naptan_450_2026-12-01.csv"),
  naptan_file,
  mode = "wb"
)

stops <- readr::read_csv(naptan_file, show_col_types = FALSE)
nrow(stops)
table(stops$StopType)
```

## Example 2: Traveline National Operator Codes (NOC)

``` r

# Live download:
# noc_file <- uk_noc_download()

# Or pinned release snapshot:
noc_file <- file.path(tempdir(), "noc_2026-12-01.xml")
utils::download.file(
  file.path(release_base, "noc_2026-12-01.xml"),
  noc_file,
  mode = "wb"
)

uk_noc_summary(noc_file)
```

## Example 3: NI Railways TransXChange 2.4 -\> GTFS

``` r

# Live download (dynamically resolved via OpenDataNI CKAN API):
# ni_zip <- uk_ni_download_timetables(feeds = "rail")[["rail"]]

# Or pinned release snapshot:
ni_zip <- file.path(tempdir(), "2026-12-01_nir-and-enterprise-10-sept-26.zip")
utils::download.file(
  file.path(release_base, "2026-12-01_nir-and-enterprise-10-sept-26.zip"),
  ni_zip,
  mode = "wb"
)

unzip(ni_zip, list = TRUE)

if (requireNamespace("UK2GTFS", quietly = TRUE)) {
  gtfs <- UK2GTFS::transxchange2gtfs(
    path_in = ni_zip,
    stop_locations = "txc",
    naptan = NULL
  )
  gtfs$routes
}
```

## Example 4: BODS Public Bulk Archives (Timetables, Fares & Disruptions)

BODS publishes 6 unauthenticated bulk ZIP archives. Note that
`timetables_txc` (~2.3 GB) and `fares` (~2.3 GB, NeTEx XML) are large
daily archives—always inspect
[`uk_bods_bulk_info()`](https://itsleeds.github.io/uktransit/reference/uk_bods_bulk_info.md)
first:

``` r

uk_bods_bulk_info()

# Small example: BODS SIRI-SX disruptions (~0.24 MB zipped -> ~4.7 MB XML)
disruptions_zip <- uk_bods_download_bulk("disruptions")
unzip(disruptions_zip, list = TRUE)
```
