# Set the uktransit Data Download Directory

Sets the `UKTRANSIT_DATA_DIRECTORY` environment variable for the current
R session. To persist across sessions, add
`UKTRANSIT_DATA_DIRECTORY=/path/to/dir` to `~/.Renviron`.

## Usage

``` r
uk_set_data_directory(data_path, create = FALSE)
```

## Arguments

- data_path:

  Path to the directory where downloaded files should be stored.

- create:

  Logical; if `TRUE`, creates `data_path` recursively when it does not
  exist. Defaults to `FALSE`.

## Value

Invisibly returns the normalised `data_path`.

## Examples

``` r
uk_set_data_directory(tempdir())
#> `UKTRANSIT_DATA_DIRECTORY` set to /tmp/RtmpXCDhu1.
```
