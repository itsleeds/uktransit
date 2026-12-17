# Download Latest Translink Timetable ZIP Archives (Experimental)

Optional/experimental helper that uses
[`uk_ni_list_resources()`](https://itsleeds.github.io/uktransit/reference/uk_ni_list_resources.md)
to resolve the current TransXChange ZIP URLs for Translink
Ulsterbus/Goldliner, Metro/Glider, and NI Railways, and downloads them
to `dest_dir`. Note that Translink timetable ZIP hosts may enforce
Cloudflare WAF checks on automated clients and upstream feed slugs may
change over time.

## Usage

``` r
uk_ni_download_timetables(
  dest_dir = uk_get_data_directory("ni/translink"),
  feeds = c("ulsterbus", "metro", "rail"),
  overwrite = FALSE
)
```

## Arguments

- dest_dir:

  Directory where the ZIP files will be saved. Defaults to
  `uk_get_data_directory("ni/translink")`.

- feeds:

  Character vector of feeds to download. Any subset of
  `c("ulsterbus", "metro", "rail")`.

- overwrite:

  Logical; overwrite existing non-empty files? Defaults to `FALSE`.

## Value

Invisibly returns a named character vector of downloaded file paths.
