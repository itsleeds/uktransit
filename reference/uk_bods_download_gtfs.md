# Download a BODS Regional or National GTFS Archive

Downloads an unauthenticated GTFS ZIP feed for `"all"` of GB or a
specific region from
`https://data.bus-data.dft.gov.uk/timetable/download/gtfs-file/<region>/`.
Note that these streaming endpoints do not return `Content-Length` on
`HEAD`.

## Usage

``` r
uk_bods_download_gtfs(
  region = "all",
  dest_dir = uk_get_data_directory("bods/gtfs"),
  filename = NULL,
  overwrite = FALSE
)
```

## Arguments

- region:

  One of
  [`uk_bods_gtfs_regions()`](https://itsleeds.github.io/uktransit/reference/uk_bods_gtfs_regions.md)
  (default `"all"`).

- dest_dir:

  Directory where the ZIP file will be saved. Defaults to
  `uk_get_data_directory("bods/gtfs")`.

- filename:

  Optional output filename. Defaults to
  `"bods_gtfs_<region>_<YYYY-MM-DD>.zip"`.

- overwrite:

  Logical; overwrite existing non-empty file? Defaults to `FALSE`.

## Value

Invisibly returns the path to the downloaded ZIP file.
