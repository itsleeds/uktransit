# Download Latest Translink Timetable ZIP Archives

Uses
[`uk_ni_list_resources()`](https://itsleeds.github.io/uktransit/reference/uk_ni_list_resources.md)
to resolve the current TransXChange ZIP URLs for Translink
Ulsterbus/Goldliner, Metro/Glider, and NI Railways, and downloads them
to `dest_dir`.

## Usage

``` r
uk_ni_download_timetables(
  dest_dir = tempdir(),
  feeds = c("ulsterbus", "metro", "rail")
)
```

## Arguments

- dest_dir:

  Directory where the ZIP files will be saved.

- feeds:

  Character vector of feeds to download. Any subset of
  `c("ulsterbus", "metro", "rail")`.

## Value

Invisibly returns a named character vector of downloaded file paths.
