# Download a Public BODS Bulk Archive

Downloads one of the unauthenticated Bus Open Data Service (BODS) bulk
ZIP archives. No API key is required for bulk downloads. Handles HTTP
302 redirects to signed CloudFront URLs and validates ZIP magic bytes.

## Usage

``` r
uk_bods_download_bulk(
  feed = c("gtfs", "timetables_txc", "fares", "disruptions", "avl_sirivm", "avl_gtfsrt",
    "coach_txc", "coach_atco_cif", "catalogue"),
  dest_dir = uk_get_data_directory("bods"),
  filename = NULL,
  overwrite = FALSE
)
```

## Arguments

- feed:

  One of `"gtfs"`, `"timetables_txc"`, `"fares"`, `"disruptions"`,
  `"avl_sirivm"`, `"avl_gtfsrt"`, `"coach_txc"`, `"coach_atco_cif"`, or
  `"catalogue"`.

- dest_dir:

  Directory where the ZIP file will be saved. Defaults to
  `uk_get_data_directory("bods")`.

- filename:

  Optional output filename. Defaults to
  `"bods_<feed>_<YYYY-MM-DD>.zip"`.

- overwrite:

  Logical; overwrite existing non-empty file? Defaults to `FALSE`.

## Value

Invisibly returns the path to the downloaded ZIP file.
