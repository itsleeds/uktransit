# Download TfL Syndication Timetable and Bus Stop Feeds

Downloads TfL's unauthenticated Journey Planner TransXChange timetables
ZIP and bus stop / sequence CSVs from
`tfl.gov.uk/tfl/syndication/feeds/`.

## Usage

``` r
uk_tfl_syndication_download(
  feeds = c("timetables", "bus_stops", "bus_sequences"),
  dest_dir = uk_get_data_directory("tfl/syndication"),
  overwrite = FALSE
)
```

## Arguments

- feeds:

  Character vector of feeds to download: any subset of
  `c("timetables", "bus_stops", "bus_sequences")`.

- dest_dir:

  Local directory to save files. Defaults to
  `uk_get_data_directory("tfl/syndication")`.

- overwrite:

  Logical; overwrite existing non-empty files? Defaults to `FALSE`.

## Value

Invisibly returns a named character vector of downloaded file paths.
