# Get the uktransit Data Download Directory

Returns the directory where downloaded datasets are stored. Follows the
`stats19` convention by checking the `UKTRANSIT_DATA_DIRECTORY`
environment variable and falling back to
[`tempdir()`](https://rdrr.io/r/base/tempfile.html) when unset.

## Usage

``` r
uk_get_data_directory(subdir = NULL)
```

## Arguments

- subdir:

  Optional subdirectory name(s) appended to the base data directory
  (e.g. `"naptan"`, `"orr/tables"`).

## Value

Character string path to the data directory (or subdirectory).

## Examples

``` r
uk_get_data_directory()
#> [1] "/tmp/RtmpaoXxuG"
uk_get_data_directory("naptan")
#> [1] "/tmp/RtmpaoXxuG/naptan"
```
