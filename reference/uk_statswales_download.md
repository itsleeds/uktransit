# Download a Dataset from the StatsWales REST API v1

Downloads a dataset directly from `https://api.stats.gov.wales/v1/` in
CSV or JSON format without authentication.

## Usage

``` r
uk_statswales_download(
  dataset_id,
  format = c("csv", "json"),
  dest_dir = uk_get_data_directory("wales/statswales"),
  filename = NULL,
  overwrite = FALSE
)
```

## Arguments

- dataset_id:

  StatsWales dataset UUID (e.g. `"2e94cd73-7ed8-453c-b59c-f8a8be235f3a"`
  for passenger journeys on local bus services).

- format:

  Output format: `"csv"` (default) or `"json"`.

- dest_dir:

  Local directory to save files. Defaults to
  `uk_get_data_directory("wales/statswales")`.

- filename:

  Optional output filename. Defaults to
  `"statswales_<dataset_id>.<format>"`.

- overwrite:

  Logical; overwrite existing non-empty file? Defaults to `FALSE`.

## Value

Invisibly returns the path to the downloaded file.
