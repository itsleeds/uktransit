# Download Resources from a London Datastore Package

Resolves resource URLs via
[`uk_london_datastore_resources()`](https://itsleeds.github.io/uktransit/reference/uk_london_datastore_resources.md)
and downloads matching files into `dest_dir`.

## Usage

``` r
uk_london_datastore_download(
  id,
  pattern = NULL,
  dest_dir = uk_get_data_directory(fs::path("tfl/london_datastore", id)),
  overwrite = FALSE,
  throttle_sec = 0.2
)
```

## Arguments

- id:

  Package slug or 5-character ID (e.g. `"ep8ow"`).

- pattern:

  Optional regular expression matched against resource URL or title.

- dest_dir:

  Local directory to save files. Defaults to
  `uk_get_data_directory(fs::path("tfl/london_datastore", id))`.

- overwrite:

  Logical; overwrite existing non-empty files? Defaults to `FALSE`.

- throttle_sec:

  Delay in seconds between downloads (default `0.2`).

## Value

Invisibly returns a character vector of downloaded file paths.
