# Download Static Timetable or Fares Archive from National Rail Data Portal

Downloads the latest CIF timetable (`"timetable"`) or fares (`"fares"`)
ZIP archive from the National Rail Data Portal using `X-Auth-Token`.

## Usage

``` r
uk_rail_download(
  feed = c("timetable", "fares"),
  dest_dir = uk_get_data_directory("rail"),
  token = NULL,
  overwrite = FALSE
)
```

## Arguments

- feed:

  Either `"timetable"` (v3.0) or `"fares"` (v2.0).

- dest_dir:

  Local directory to save the downloaded ZIP archive. Defaults to
  `uk_get_data_directory("rail")`.

- token:

  Optional auth token from
  [`uk_rail_authenticate()`](https://itsleeds.github.io/uktransit/reference/uk_rail_authenticate.md).
  If `NULL`, authenticates automatically using `NRDP_USER` and
  `NRDP_PASS`.

- overwrite:

  Logical; overwrite existing non-empty file? Defaults to `FALSE`.

## Value

Invisibly returns the path to the downloaded ZIP file.
