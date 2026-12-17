# Importing Real UK Open Transport Datasets

The examples and figures below are generated from live UK open-licence
transport endpoints, with archived 2026-12-01 GitHub release snapshots
as an automatic fallback when an upstream portal is temporarily
unreachable.

## Direct Upstream Endpoints

Each example below links to the live external dataset hosted outside
GitHub:

- NaPTAN West Yorkshire (ATCO 450) CSV on DfT NaPTAN API v1:
  <https://naptan.api.dft.gov.uk/v1/access-nodes?atcoAreaCodes=450&dataFormat=csv>
- Traveline National Operator Codes (NOC) XML on Traveline Data:
  <https://www.travelinedata.org.uk/noc/api/1.0/nocrecords.xml>
- Northern Ireland Translink catalogue on OpenDataNI CKAN API
  (optional/experimental):
  <https://admin.opendatani.gov.uk/api/3/action/package_search?q=organization:translink&rows=50>
- BODS public bulk timetables (GTFS):
  <https://data.bus-data.dft.gov.uk/timetable/download/gtfs-file/all/>
- BODS public bulk timetables (TransXChange):
  <https://data.bus-data.dft.gov.uk/timetable/download/bulk_archive>
- BODS public bulk fares (NeTEx):
  <https://data.bus-data.dft.gov.uk/fares/download/bulk_archive>
- BODS public bulk disruptions (SIRI-SX):
  <https://data.bus-data.dft.gov.uk/disruptions/download/bulk_archive>
- BODS public coach data (TransXChange 2.4 PTI):
  <https://coach.bus-data.dft.gov.uk/TxC-2.4.zip>
- BODS public coach data (ATCO-CIF):
  <https://coach.bus-data.dft.gov.uk/ATCO-CIF.zip>
- BODS data catalogue (CSV metadata archive):
  <https://data.bus-data.dft.gov.uk/catalogue/>

For reproducible offline snapshots from 2026-12-01, matching files are
also archived at
<https://github.com/itsleeds/uktransit/releases/tag/data-2026-12-01>.

## Example 1: NaPTAN Stops (West Yorkshire, ATCO 450)

Download stops directly from the DfT NaPTAN v1 API
(<https://naptan.api.dft.gov.uk/v1/access-nodes?atcoAreaCodes=450&dataFormat=csv>)
and inspect stop types and locations:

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

naptan_file <- fetch_or_release(
  uk_naptan_download(atco_area_codes = "450", format = "csv"),
  "naptan_450_2026-12-01.csv"
)
stops <- readr::read_csv(naptan_file, show_col_types = FALSE)
nrow(stops)
#> [1] 16644

stop_counts <- sort(table(stops$StopType))
par(mar = c(4.4, 6.5, 3.0, 1.5), bg = "#ffffff")
barplot(
  stop_counts,
  horiz = TRUE,
  las = 1,
  border = NA,
  col = "#0f4c5c",
  xlab = "Number of stops",
  main = "NaPTAN Stops by Type (West Yorkshire, ATCO 450)",
  panel.first = grid(nx = NULL, ny = NA, col = "#e5e7eb", lty = 1)
)
```

![](open-datasets_files/figure-html/naptan-stops-1.png)

``` r

ok <- !is.na(stops$Longitude) & !is.na(stops$Latitude)
lon <- stops$Longitude[ok]
lat <- stops$Latitude[ok]
is_rail <- stops$StopType[ok] %in% c("RLY", "RSE")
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
  main = "West Yorkshire NaPTAN Stops by Mode",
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

![](open-datasets_files/figure-html/naptan-map-1.png)

## Example 2: Traveline National Operator Codes (NOC)

Download the live XML database from
<https://www.travelinedata.org.uk/noc/api/1.0/nocrecords.xml> and
summarise its tables:

``` r

noc_file <- fetch_or_release(uk_noc_download(), "noc_2026-12-01.xml")
noc_summary <- uk_noc_summary(noc_file)
noc_summary$generation_date
#> [1] "2026-12-17T12:50:52+00:00"
noc_summary$tables
#>                 table records
#> 1           DataOwner       1
#> 2              Groups      93
#> 3             Licence    2054
#> 4 ManagementDivisions    3064
#> 5            NOCTable    3287
#> 6            NOCLines    3547
#> 7           Operators    3138
#> 8          PublicName    3244

tbl <- noc_summary$tables[order(noc_summary$tables$records), ]
par(mar = c(4.4, 11.0, 3.0, 1.5), bg = "#ffffff")
barplot(
  tbl$records,
  names.arg = tbl$table,
  horiz = TRUE,
  las = 1,
  border = NA,
  col = "#d98218",
  xlab = "Record count",
  main = "Traveline NOC XML Table Sizes",
  panel.first = grid(nx = NULL, ny = NA, col = "#e5e7eb", lty = 1)
)
```

![](open-datasets_files/figure-html/noc-tables-1.png)

## Example 3: Northern Ireland Railways TransXChange 2.4 (Optional / Experimental)

Northern Ireland (Translink / OpenDataNI) support is optional and
experimental because upstream Translink timetable ZIP hosts may enforce
Cloudflare WAF checks on automated clients (falling back to the archived
2026-12-01 snapshot below when blocked). Query the OpenDataNI CKAN API
(<https://admin.opendatani.gov.uk/api/3/action/package_search?q=organization:translink&rows=50>)
to resolve the current TransXChange ZIP URL dynamically and plot the
embedded station coordinates:

``` r

ni_zips <- tryCatch(uk_ni_list_resources(format_filter = "ZIP"), error = function(e) NULL)
if (!is.null(ni_zips)) head(ni_zips[, c("dataset_slug", "resource_name", "metadata_modified")], 5)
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
#>            metadata_modified
#> 1 2026-11-13T09:11:53.295797
#> 2 2026-11-13T08:57:39.017361
#> 3 2026-10-02T09:48:43.277273
#> 4 2025-09-23T14:22:07.089663
#> 5 2025-09-23T14:19:15.640637

ni_zip <- fetch_or_release(
  uk_ni_download_timetables(feeds = "rail")[["rail"]],
  "2026-12-01_nir-and-enterprise-10-sept-26.zip"
)
ni_dir <- file.path(tempdir(), "ni_rail_txc")
xml_files <- unzip(ni_zip, exdir = ni_dir)

doc <- xml2::read_xml(xml_files[1])
ns <- xml2::xml_ns_rename(xml2::xml_ns(doc), d1 = "txc")
lons <- as.numeric(xml2::xml_text(xml2::xml_find_all(doc, ".//txc:StopPoint//txc:Longitude", ns)))
lats <- as.numeric(xml2::xml_text(xml2::xml_find_all(doc, ".//txc:StopPoint//txc:Latitude", ns)))
ok_ni <- !is.na(lons) & !is.na(lats) & lons < 0 & lats > 50
asp_ni <- 1 / cos(mean(lats[ok_ni]) * pi / 180)

par(mar = c(4.2, 4.4, 3.0, 1.2), bg = "#ffffff")
plot(
  lons[ok_ni],
  lats[ok_ni],
  asp = asp_ni,
  pch = 21,
  cex = 0.9,
  bg = "#0f4c5c",
  col = "#ffffff",
  lwd = 0.6,
  xlab = "Longitude (deg E)",
  ylab = "Latitude (deg N)",
  main = "Northern Ireland Railways & Enterprise Stops",
  las = 1,
  bty = "l",
  panel.first = grid(col = "#e5e7eb", lty = 1)
)
legend(
  "bottomright",
  legend = "NIR & Enterprise rail stops",
  pch = 21,
  pt.cex = 1.0,
  col = "#ffffff",
  pt.bg = "#0f4c5c",
  bty = "n",
  cex = 0.85
)
```

![](open-datasets_files/figure-html/ni-rail-1.png)

## Example 4: BODS Public Bulk Archives (Timetables, Fares, and Disruptions)

BODS publishes nine unauthenticated bulk ZIP archives at
<https://data.bus-data.dft.gov.uk/>. Because `timetables_txc` (around
2.3 GB) and `fares` (around 2.3 GB, NeTEx XML) are large daily archives,
inspect metadata via `HEAD` requests before downloading:

``` r

bods_meta <- uk_bods_bulk_info()
bods_meta[, c("feed", "status", "size_mb", "last_modified")]
#>             feed status size_mb                 last_modified
#> 1           gtfs    200      NA                          <NA>
#> 2 timetables_txc    200 2125.01 Thu, 17 Dec 2026 00:31:59 GMT
#> 3          fares    200 2079.59 Thu, 17 Dec 2026 00:34:07 GMT
#> 4    disruptions    200    0.20 Thu, 17 Dec 2026 12:50:58 GMT
#> 5     avl_sirivm    200    2.40 Thu, 17 Dec 2026 12:51:30 GMT
#> 6     avl_gtfsrt    200    1.80 Thu, 17 Dec 2026 12:51:28 GMT
#> 7      coach_txc    200    3.92 Fri, 11 Dec 2026 15:31:07 GMT
#> 8 coach_atco_cif    200    0.59 Fri, 11 Dec 2026 15:31:06 GMT
#> 9      catalogue    200   24.89 Thu, 17 Dec 2026 12:36:47 GMT

disruptions_zip <- fetch_or_release(
  uk_bods_download_bulk("disruptions"),
  "bods_disruptions_2026-12-01.zip"
)
unzip(disruptions_zip, list = TRUE)
#>         Name  Length                Date
#> 1 sirisx.xml 3957900 2026-12-17 12:51:00

known <- bods_meta[!is.na(bods_meta$size_mb) & bods_meta$size_mb > 0, ]
known <- known[order(known$size_mb), ]
par(mar = c(4.4, 9.5, 3.0, 1.5), bg = "#ffffff")
barplot(
  known$size_mb,
  names.arg = known$feed,
  horiz = TRUE,
  las = 1,
  log = "x",
  xlim = c(0.1, 10000),
  xaxt = "n",
  border = NA,
  col = "#2a6f82",
  xlab = "Archive size in MB (log scale)",
  main = "BODS Public Bulk Archive Sizes",
  panel.first = grid(nx = NULL, ny = NA, col = "#e5e7eb", lty = 1)
)
axis(1, at = c(0.1, 1, 10, 100, 1000, 5000), labels = c("0.1", "1", "10", "100", "1,000", "5,000"))
```

![](open-datasets_files/figure-html/bods-sizes-1.png)
