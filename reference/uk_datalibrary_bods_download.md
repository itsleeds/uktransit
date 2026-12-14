# Download Daily BODS Archives from Open Innovations Data Library

Downloads archived daily BODS timetable (`"timetables"`) or ~30s bundled
GTFS-RT (`"gtfsrt"`) ZIPs from
`https://data.datalibrary.uk/transport/BODS-ARCHIVE/`. Enforces polite
throttling (`>= 2s` by default) and skips missing `404` dates with a
warning.

## Usage

``` r
uk_datalibrary_bods_download(
  feed = c("timetables", "gtfsrt"),
  dates,
  dest_dir = NULL,
  overwrite = FALSE,
  throttle_sec = 3
)
```

## Arguments

- feed:

  Either `"timetables"` or `"gtfsrt"`.

- dates:

  Vector of `Date` objects or `"YYYY-MM-DD"` strings.

- dest_dir:

  Local directory to save files. Defaults to
  `uk_get_data_directory(fs::path("datalibrary_bods", feed))`.

- overwrite:

  Logical; overwrite existing non-empty files? Defaults to `FALSE`.

- throttle_sec:

  Minimum delay in seconds between requests (default `3`).

## Value

Invisibly returns a character vector of downloaded file paths.
