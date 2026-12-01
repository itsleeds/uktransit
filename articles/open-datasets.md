# Importing Real UK Open Transport Datasets

> Placeholder vignette: examples and plots below are generated live from
> real UK open-licence endpoints and will be expanded as the package
> matures.

## Direct Upstream Endpoints

Each example below links to the live external dataset hosted outside
GitHub:

- NaPTAN West Yorkshire (ATCO 450) CSV on DfT NaPTAN API v1:
  <https://naptan.api.dft.gov.uk/v1/access-nodes?atcoAreaCodes=450&dataFormat=csv>
- Traveline National Operator Codes (NOC) XML on Traveline Data:
  <https://www.travelinedata.org.uk/noc/api/1.0/nocrecords.xml>
- Northern Ireland Translink catalogue on OpenDataNI CKAN API:
  <https://admin.opendatani.gov.uk/api/3/action/package_search?q=organization:translink&rows=50>
- BODS public bulk timetables (GTFS):
  <https://data.bus-data.dft.gov.uk/timetable/download/gtfs-file/all/>
- BODS public bulk timetables (TransXChange):
  <https://data.bus-data.dft.gov.uk/timetable/download/bulk_archive>
- BODS public bulk fares (NeTEx):
  <https://data.bus-data.dft.gov.uk/fares/download/bulk_archive>
- BODS public bulk disruptions (SIRI-SX):
  <https://data.bus-data.dft.gov.uk/disruptions/download/bulk_archive>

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
#> [1] 16642

stop_counts <- sort(table(stops$StopType))
par(mar = c(5, 6, 3, 2))
barplot(
  stop_counts,
  horiz = TRUE,
  las = 1,
  col = "#1f77b4",
  xlab = "Number of stops",
  main = "NaPTAN Stops by Type (West Yorkshire, ATCO 450)"
)
```

![](open-datasets_files/figure-html/naptan-stops-1.png)

``` r

ok <- !is.na(stops$Longitude) & !is.na(stops$Latitude)
is_rail <- stops$StopType[ok] == "RLY"
plot(
  stops$Longitude[ok],
  stops$Latitude[ok],
  pch = ".",
  col = "#1f77b4",
  xlab = "Longitude",
  ylab = "Latitude",
  main = "West Yorkshire NaPTAN Stops (Rail Stations in Red)"
)
points(
  stops$Longitude[ok][is_rail],
  stops$Latitude[ok][is_rail],
  pch = 19,
  cex = 0.7,
  col = "#d62728"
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
#> [1] "2026-12-01T14:36:44+00:00"
noc_summary$tables
#>                 table records
#> 1           DataOwner       1
#> 2              Groups      93
#> 3             Licence    2054
#> 4 ManagementDivisions    3063
#> 5            NOCTable    3286
#> 6            NOCLines    3546
#> 7           Operators    3137
#> 8          PublicName    3243

tbl <- noc_summary$tables[order(noc_summary$tables$records), ]
par(mar = c(5, 11, 3, 2))
barplot(
  tbl$records,
  names.arg = tbl$table,
  horiz = TRUE,
  las = 1,
  col = "#ff7f0e",
  xlab = "Record count",
  main = "Traveline NOC XML Table Sizes"
)
```

![](open-datasets_files/figure-html/noc-tables-1.png)

## Example 3: Northern Ireland Railways TransXChange 2.4

Query the OpenDataNI CKAN API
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

plot(
  lons[ok_ni],
  lats[ok_ni],
  pch = 19,
  cex = 0.7,
  col = "#9467bd",
  xlab = "Longitude",
  ylab = "Latitude",
  main = "Northern Ireland Railways and Enterprise Stops (TransXChange 2.4)"
)
```

![](open-datasets_files/figure-html/ni-rail-1.png)

## Example 4: BODS Public Bulk Archives (Timetables, Fares, and Disruptions)

BODS publishes six unauthenticated bulk ZIP archives at
<https://data.bus-data.dft.gov.uk/>. Because `timetables_txc` (around
2.3 GB) and `fares` (around 2.3 GB, NeTEx XML) are large daily archives,
inspect metadata via `HEAD` requests before downloading:

``` r

bods_meta <- uk_bods_bulk_info()
bods_meta[, c("feed", "status", "size_mb", "last_modified")]
#>             feed status size_mb                 last_modified
#> 1           gtfs    200      NA                          <NA>
#> 2 timetables_txc    200 2320.55 Tue, 01 Dec 2026 00:36:38 GMT
#> 3          fares    200 2272.86 Tue, 01 Dec 2026 01:05:39 GMT
#> 4    disruptions    200    0.24 Tue, 01 Dec 2026 16:23:27 GMT
#> 5     avl_sirivm    200    2.40 Tue, 01 Dec 2026 16:24:20 GMT
#> 6     avl_gtfsrt    200    1.80 Tue, 01 Dec 2026 16:24:19 GMT

disruptions_zip <- fetch_or_release(
  uk_bods_download_bulk("disruptions"),
  "bods_disruptions_2026-12-01.zip"
)
unzip(disruptions_zip, list = TRUE)
#>         Name  Length                Date
#> 1 sirisx.xml 4860980 2026-12-01 16:23:00

known <- bods_meta[!is.na(bods_meta$size_mb) & bods_meta$size_mb > 0, ]
known <- known[order(known$size_mb), ]
par(mar = c(5, 9, 3, 2))
barplot(
  known$size_mb,
  names.arg = known$feed,
  horiz = TRUE,
  las = 1,
  log = "x",
  col = "#2ca02c",
  xlab = "Archive size in MB (log scale)",
  main = "BODS Public Bulk Archive Sizes"
)
```

![](open-datasets_files/figure-html/bods-sizes-1.png)
