# Download a Public BODS Bulk Archive

Downloads one of the unauthenticated Bus Open Data Service (BODS) bulk
ZIP archives. No API key is required for bulk downloads.

## Usage

``` r
uk_bods_download_bulk(
  feed = c("gtfs", "timetables_txc", "fares", "disruptions", "avl_sirivm", "avl_gtfsrt"),
  dest_dir = tempdir(),
  filename = NULL
)
```

## Arguments

- feed:

  One of `"gtfs"`, `"timetables_txc"`, `"fares"`, `"disruptions"`,
  `"avl_sirivm"`, or `"avl_gtfsrt"`.

- dest_dir:

  Directory where the ZIP file will be saved.

- filename:

  Optional output filename. Defaults to
  `"bods_<feed>_<YYYY-MM-DD>.zip"`.

## Value

Invisibly returns the path to the downloaded ZIP file.
