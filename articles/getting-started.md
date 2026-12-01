# Getting Started with uktransit

`uktransit` provides programmatic access to UK public transport
timetable, stop, operator, fare, and disruption datasets as part of the
**SCRAPE** (Systematic Collection and Research of APIs for Public
Evidence) project.

> *Placeholder vignette — examples below show the core `uktransit`
> workflow against real UK open datasets and will be expanded as the
> package matures.*

## Installation

``` r

# install.packages("pak")
pak::pak("itsleeds/uktransit")

# Optional: install UK2GTFS for TransXChange/CIF -> GTFS conversion
pak::pak("itsleeds/UK2GTFS")
```

## 1. Open Datasets (No Credentials Required)

Several major UK transport feeds require **no API key or login**:

``` r

library(uktransit)

# 1. NaPTAN bus/rail stop locations (filter by ATCO area code, e.g. 450 = West Yorkshire)
naptan_path <- uk_naptan_download(atco_area_codes = "450", format = "csv")
stops <- readr::read_csv(naptan_path, show_col_types = FALSE)
head(stops[, c("ATCOCode", "CommonName", "Longitude", "Latitude", "StopType")])

# 2. Traveline National Operator Codes (NOC) complete XML
noc_path <- uk_noc_download()
uk_noc_summary(noc_path)

# 3. Northern Ireland (Translink / OpenDataNI) timetables via CKAN
uk_ni_list_resources(format_filter = "ZIP")
ni_rail_zip <- uk_ni_download_timetables(feeds = "rail")

# 4. BODS public bulk archive metadata (sizes & Last-Modified before downloading)
uk_bods_bulk_info()
```

## 2. Authenticated Datasets (`.Renviron`)

For the BODS REST API, Traveline National Dataset (TNDS) FTP, and
National Rail Data Portal (NRDP), store credentials in your
`~/.Renviron` file (never commit credentials to Git):

``` text
BODS_API_KEY="your-bods-api-key"
TNDS_USER="your-tnds-ftp-username"
TNDS_PASS="your-tnds-ftp-password"
NRDP_USER="your-nrdp-email"
NRDP_PASS="your-nrdp-password"
```

``` r

# List regional TransXChange ZIP archives on the TNDS FTP server
uk_tnds_list()

# Download Yorkshire regional timetables from TNDS
uk_tnds_download("Y.zip")

# Download heavy rail CIF timetables or RSPS5045 fares from NRDP
uk_rail_download(feed = "timetable")
uk_rail_download(feed = "fares")
```

## 3. Handing Off to `UK2GTFS` (Optional)

`uktransit` keeps `UK2GTFS` in `Suggests` so archiving servers stay
lightweight. When `UK2GTFS` is installed, you can pass downloaded
TransXChange archives directly to
[`UK2GTFS::transxchange2gtfs()`](https://itsleeds.github.io/UK2GTFS/reference/transxchange2gtfs.html):

``` r

if (requireNamespace("UK2GTFS", quietly = TRUE)) {
  gtfs <- UK2GTFS::transxchange2gtfs(
    path_in = ni_rail_zip[["rail"]],
    stop_locations = "txc",
    naptan = NULL
  )
  UK2GTFS::gtfs_summary(gtfs)
}
```
