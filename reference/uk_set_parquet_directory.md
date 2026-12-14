# Set the uktransit Parquet / Silver Directory

Sets the `UKTRANSIT_PARQUET_DIRECTORY` environment variable for the
current R session. To persist across sessions, add
`UKTRANSIT_PARQUET_DIRECTORY=/path/to/dir` to `~/.Renviron`.

## Usage

``` r
uk_set_parquet_directory(parquet_path, create = TRUE)
```

## Arguments

- parquet_path:

  Path to the directory for Parquet / Silver outputs.

- create:

  Logical; if `TRUE` (default), creates `parquet_path` recursively if it
  does not exist.

## Value

Invisibly returns the normalised `parquet_path`.
