# Getting Started with uktransit

`uktransit` provides programmatic access to UK public transport
timetable, stop, operator, fare, and disruption datasets as part of the
SCRAPE (Systematic Collection and Research of APIs for Public Evidence)
project.

> Placeholder vignette: code chunks and visualisations below are
> unevaluated placeholders illustrating the core `uktransit` workflow
> against live UK open data endpoints.

## Official Data Endpoints

The package connects directly to the upstream UK transport portals and
APIs:

- DfT NaPTAN portal and Access Nodes API v1:
  <https://beta-naptan.dft.gov.uk/> and
  <https://naptan.api.dft.gov.uk/v1/access-nodes?dataFormat=csv>
- Traveline National Operator Codes (NOC) portal and XML API:
  <https://www.travelinedata.org.uk/noc/advanced> and
  <https://www.travelinedata.org.uk/noc/api/1.0/nocrecords.xml>
- OpenDataNI Translink catalogue and CKAN API:
  <https://admin.opendatani.gov.uk/dataset?organization=translink> and
  <https://admin.opendatani.gov.uk/api/3/action/package_search?q=organization:translink&rows=50>
- DfT Bus Open Data Service (BODS) API and public bulk archives:
  <https://data.bus-data.dft.gov.uk/api/>,
  <https://data.bus-data.dft.gov.uk/timetable/download/gtfs-file/all/>,
  and <https://data.bus-data.dft.gov.uk/timetable/download/bulk_archive>
- Traveline National Dataset (TNDS) FTP information:
  <https://www.travelinedata.org.uk/traveline-open-data/traveline-national-dataset>
- National Rail Data Portal (NRDP):
  <https://opendata.nationalrail.co.uk/>

## Installation

``` r

# install.packages("pak")
pak::pak("itsleeds/uktransit")

# Optional: install UK2GTFS for TransXChange and CIF to GTFS conversion
pak::pak("itsleeds/UK2GTFS")
```

## 1. Open Datasets (No Credentials Required)

Several major UK transport feeds require no API key or login:

``` r

library(uktransit)

# 1. NaPTAN bus and rail stop locations (filter by ATCO area code, e.g. 450 for West Yorkshire)
naptan_path <- uk_naptan_download(atco_area_codes = "450", format = "csv")
stops <- readr::read_csv(naptan_path, show_col_types = FALSE)
head(stops[, c("ATCOCode", "CommonName", "Longitude", "Latitude", "StopType")])

# 2. Traveline National Operator Codes (NOC) complete XML
noc_path <- uk_noc_download()
noc_info <- uk_noc_summary(noc_path)
noc_info$tables

# 3. Northern Ireland (Translink / OpenDataNI) timetables via CKAN
uk_ni_list_resources(format_filter = "ZIP")
ni_rail_zip <- uk_ni_download_timetables(feeds = "rail")

# 4. BODS public bulk archive metadata (sizes and Last-Modified before downloading)
bods_info <- uk_bods_bulk_info()
bods_info
```

## 2. Quick Visualisations (Placeholder Outputs)

The snippets below illustrate quick exploratory plots built with base R
graphics (kept unevaluated as placeholders):

``` r

# Spatial distribution of NaPTAN stops in West Yorkshire (ATCO 450)
valid_coords <- !is.na(stops$Longitude) & !is.na(stops$Latitude)
plot(
  stops$Longitude[valid_coords],
  stops$Latitude[valid_coords],
  pch = ".",
  col = "#1f77b4",
  xlab = "Longitude",
  ylab = "Latitude",
  main = "NaPTAN Stops in West Yorkshire (ATCO 450)"
)

# Relative sizes (MB) of unauthenticated BODS bulk archives
sizes <- bods_info[!is.na(bods_info$size_mb), ]
par(mar = c(5, 9, 3, 2))
barplot(
  sizes$size_mb,
  names.arg = sizes$feed,
  horiz = TRUE,
  las = 1,
  col = "#2ca02c",
  xlab = "Archive size (MB)",
  main = "BODS Public Bulk Archive Sizes"
)
```

## 3. Authenticated Datasets (`.Renviron`)

For the BODS REST API, Traveline National Dataset (TNDS) FTP, and
National Rail Data Portal (NRDP), store credentials in your
`~/.Renviron` file and never commit credentials to Git:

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

## 4. Handing Off to `UK2GTFS` (Optional)

`uktransit` keeps `UK2GTFS` in `Suggests` so archiving servers stay
lightweight. When `UK2GTFS` is installed, downloaded TransXChange
archives can be passed directly to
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
