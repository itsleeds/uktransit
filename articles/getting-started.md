# Getting Started with uktransit

`uktransit` provides programmatic access to UK public transport
timetable, stop, operator, fare, and disruption datasets as part of the
SCRAPE (Systematic Collection and Research of APIs for Public Evidence)
project. The unauthenticated examples below run against live UK
open-data endpoints (with archived release snapshots as fallback);
authenticated examples (TNDS and National Rail) are shown as unevaluated
code.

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

release_base <- "https://github.com/itsleeds/uktransit/releases/download/data-2026-12-01"
fetch_or_release <- function(expr, asset) {
  tryCatch(expr, error = function(e) {
    dest <- file.path(tempdir(), asset)
    utils::download.file(file.path(release_base, asset), dest, mode = "wb", quiet = TRUE)
    dest
  })
}

# 1. NaPTAN bus and rail stop locations (filter by ATCO area code, e.g. 450 for West Yorkshire)
naptan_path <- fetch_or_release(
  uk_naptan_download(atco_area_codes = "450", format = "csv"),
  "naptan_450_2026-12-01.csv"
)
stops <- readr::read_csv(naptan_path, show_col_types = FALSE)
head(stops[, c("ATCOCode", "CommonName", "Longitude", "Latitude", "StopType")])
#> # A tibble: 6 × 5
#>   ATCOCode  CommonName      Longitude Latitude StopType
#>   <chr>     <chr>               <dbl>    <dbl> <chr>   
#> 1 450010001 Helston Road        -1.56     53.8 BCT     
#> 2 450010002 Padstow Gardens     -1.56     53.7 BCT     
#> 3 450010003 Helston Walk        -1.56     53.7 BCT     
#> 4 450010004 Bodmin Crescent     -1.55     53.7 BCT     
#> 5 450010005 Bodmin Road         -1.56     53.8 BCT     
#> 6 450010006 Bodmin Road         -1.56     53.8 BCT

# 2. Traveline National Operator Codes (NOC) complete XML
noc_path <- fetch_or_release(uk_noc_download(), "noc_2026-12-01.xml")
#> Warning: Attempt 1 failed (HTTP 530.); retrying in 2.2s...
#> Warning: Attempt 2 failed (HTTP 530.); retrying in 4.4s...
#> Warning: Attempt 3 failed (HTTP 530.); retrying in 8.5s...
#> Warning: Attempt 4 failed (HTTP 530.); retrying in 16.1s...
noc_info <- uk_noc_summary(noc_path)
noc_info$tables
#>                 table records
#> 1           DataOwner       1
#> 2              Groups      93
#> 3             Licence    2054
#> 4 ManagementDivisions    3063
#> 5            NOCTable    3286
#> 6            NOCLines    3546
#> 7           Operators    3137
#> 8          PublicName    3243

# 3. Northern Ireland (Translink / OpenDataNI) timetables via CKAN
ni_res <- tryCatch(uk_ni_list_resources(format_filter = "ZIP"), error = function(e) NULL)
if (!is.null(ni_res)) head(ni_res[, c("dataset_slug", "resource_name")], 5)
#>                                                   dataset_slug
#> 1        ulsterbus-and-goldline-timetable-data-from-08-11-2023
#> 2 metro-timetable-data-valid-from-18-june-until-31-august-2016
#> 3                                                nir20160126v2
#> 4                                   translink-ulsterbus-routes
#> 5                                   translink-metro-bus-routes
#>                                         resource_name
#> 1                                Ulsterbus Timetables
#> 2                           Metro & Glider timetables
#> 3                          NIR Rail TransXchange data
#> 4                          Translink Ulsterbus Routes
#> 5 Translink Metro Routes - updated 23 September 2025.

# 4. BODS public bulk archive metadata (sizes and Last-Modified before downloading)
bods_info <- uk_bods_bulk_info()
bods_info[, c("feed", "status", "size_mb", "last_modified")]
#>             feed status size_mb                 last_modified
#> 1           gtfs    200      NA                          <NA>
#> 2 timetables_txc    200 2541.87 Mon, 14 Dec 2026 00:32:00 GMT
#> 3          fares    200 2155.29 Mon, 14 Dec 2026 00:34:09 GMT
#> 4    disruptions    200    0.18 Mon, 14 Dec 2026 14:39:22 GMT
#> 5     avl_sirivm    200    2.29 Mon, 14 Dec 2026 14:40:01 GMT
#> 6     avl_gtfsrt    200    1.72 Mon, 14 Dec 2026 14:39:59 GMT
```

## 2. Quick Visualisations

``` r

valid_coords <- !is.na(stops$Longitude) & !is.na(stops$Latitude)
lon <- stops$Longitude[valid_coords]
lat <- stops$Latitude[valid_coords]
stype <- stops$StopType[valid_coords]
is_rail <- stype %in% c("RLY", "RSE")
asp_wy <- 1 / cos(mean(lat) * pi / 180)

par(mar = c(4.2, 4.4, 3.0, 1.2), bg = "#ffffff")
plot(
  lon[!is_rail],
  lat[!is_rail],
  asp = asp_wy,
  pch = 16,
  cex = 0.25,
  col = grDevices::adjustcolor("#2a6f82", alpha.f = 0.28),
  xlab = "Longitude (deg E)",
  ylab = "Latitude (deg N)",
  main = "NaPTAN Stops in West Yorkshire (ATCO 450)",
  las = 1,
  bty = "l",
  panel.first = grid(col = "#e5e7eb", lty = 1)
)
points(
  lon[is_rail],
  lat[is_rail],
  pch = 21,
  cex = 0.9,
  bg = "#d1495b",
  col = "#ffffff",
  lwd = 0.6
)
legend(
  "topright",
  legend = c("Bus & coach stops", "Rail entrances / stations"),
  pch = c(16, 21),
  pt.cex = c(0.8, 1.0),
  col = c("#2a6f82", "#ffffff"),
  pt.bg = c("#2a6f82", "#d1495b"),
  bty = "n",
  cex = 0.85
)
```

![](getting-started_files/figure-html/quick-plots-1.png)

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
  ni_rail_zip <- uk_ni_download_timetables(feeds = "rail")
  gtfs <- UK2GTFS::transxchange2gtfs(
    path_in = ni_rail_zip[["rail"]],
    stop_locations = "txc",
    naptan = NULL
  )
  UK2GTFS::gtfs_summary(gtfs)
}
```
