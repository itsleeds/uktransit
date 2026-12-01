# Importing Real UK Open Transport Datasets

> Placeholder vignette: code chunks and plots below are unevaluated
> placeholders demonstrating how to import and visualise real UK
> open-licence datasets directly from official endpoints, with optional
> pinned snapshots on GitHub Releases.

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

naptan_file <- uk_naptan_download(atco_area_codes = "450", format = "csv")
stops <- readr::read_csv(naptan_file, show_col_types = FALSE)
nrow(stops)

# Visualisation placeholder: stop counts by StopType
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

# Visualisation placeholder: geographic map of stop locations
ok <- !is.na(stops$Longitude) & !is.na(stops$Latitude)
plot(
  stops$Longitude[ok],
  stops$Latitude[ok],
  pch = ".",
  col = ifelse(stops$StopType[ok] == "RLY", "#d62728", "#1f77b4"),
  xlab = "Longitude",
  ylab = "Latitude",
  main = "West Yorkshire NaPTAN Stops (Rail Highlighted in Red)"
)
```

## Example 2: Traveline National Operator Codes (NOC)

Download the live XML database from
<https://www.travelinedata.org.uk/noc/api/1.0/nocrecords.xml> and
summarise its tables:

``` r

noc_file <- uk_noc_download()
noc_summary <- uk_noc_summary(noc_file)
noc_summary$generation_date
noc_summary$tables

# Visualisation placeholder: record counts per NOC XML table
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

## Example 3: Northern Ireland Railways TransXChange 2.4 to GTFS

Query the OpenDataNI CKAN API
(<https://admin.opendatani.gov.uk/api/3/action/package_search?q=organization:translink&rows=50>)
to resolve the current TransXChange ZIP URL dynamically, then optionally
convert to GTFS with `UK2GTFS`:

``` r

ni_zips <- uk_ni_list_resources(format_filter = "ZIP")
ni_zips[, c("dataset_slug", "resource_name", "metadata_modified")]

ni_zip <- uk_ni_download_timetables(feeds = "rail")[["rail"]]
unzip(ni_zip, list = TRUE)

if (requireNamespace("UK2GTFS", quietly = TRUE)) {
  gtfs <- UK2GTFS::transxchange2gtfs(
    path_in = ni_zip,
    stop_locations = "txc",
    naptan = NULL
  )

  # Visualisation placeholder: NI Railways station coordinates
  plot(
    gtfs$stops$stop_lon,
    gtfs$stops$stop_lat,
    pch = 19,
    cex = 0.7,
    col = "#9467bd",
    xlab = "Longitude",
    ylab = "Latitude",
    main = "Northern Ireland Railways and Enterprise Stops (GTFS)"
  )
}
```

## Example 4: BODS Public Bulk Archives (Timetables, Fares, and Disruptions)

BODS publishes six unauthenticated bulk ZIP archives at
<https://data.bus-data.dft.gov.uk/>. Because `timetables_txc` (around
2.3 GB) and `fares` (around 2.3 GB, NeTEx XML) are large daily archives,
inspect metadata via `HEAD` requests before downloading:

``` r

bods_meta <- uk_bods_bulk_info()
bods_meta[, c("feed", "status", "size_mb", "last_modified")]

# Download the lightweight SIRI-SX disruptions snapshot (around 0.24 MB zipped)
disruptions_zip <- uk_bods_download_bulk("disruptions")
unzip(disruptions_zip, list = TRUE)

# Visualisation placeholder: compare BODS bulk archive sizes (log scale)
known <- bods_meta[!is.na(bods_meta$size_mb), ]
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
