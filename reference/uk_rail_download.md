# Download Static Timetable or Fares Archive from National Rail Data Portal

Downloads the latest CIF timetable (`"timetable"`) or fares (`"fares"`)
ZIP archive from the National Rail Data Portal using `X-Auth-Token`.

## Usage

``` r
uk_rail_download(
  feed = c("timetable", "fares"),
  dest_dir = tempdir(),
  token = NULL
)
```

## Arguments

- feed:

  Either `"timetable"` (v3.0) or `"fares"` (v2.0).

- dest_dir:

  Local directory to save the downloaded ZIP archive.

- token:

  Optional auth token from
  [`uk_rail_authenticate()`](https://itsleeds.github.io/uktransit/reference/uk_rail_authenticate.md).
  If `NULL`, authenticates automatically using `NRDP_USER` and
  `NRDP_PASS`.

## Value

Invisibly returns the path to the downloaded ZIP file.
