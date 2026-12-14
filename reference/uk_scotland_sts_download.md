# Download Scottish Transport Statistics Workbooks

Lists spreadsheets via
[`uk_scotland_sts_list()`](https://itsleeds.github.io/uktransit/reference/uk_scotland_sts_list.md)
and downloads matching workbooks to `dest_dir`.

## Usage

``` r
uk_scotland_sts_download(
  year = 2025,
  pattern = NULL,
  dest_dir = uk_get_data_directory(paste0("scotland/sts_", as.integer(year))),
  overwrite = FALSE,
  throttle_sec = 0.2
)
```

## Arguments

- year:

  Publication edition year (default `2025`).

- pattern:

  Optional regular expression matched against `filename` or `title`.

- dest_dir:

  Local directory to save files. Defaults to
  `uk_get_data_directory(paste0("scotland/sts_", year))`.

- overwrite:

  Logical; overwrite existing non-empty files? Defaults to `FALSE`.

- throttle_sec:

  Delay in seconds between downloads (default `0.2`).

## Value

Invisibly returns a character vector of downloaded file paths.
