# Compute Total Disk Usage in GB Under the Data Directory

Resolves symlinks via
[`fs::path_real()`](https://fs.r-lib.org/reference/path_math.html) and
sums file sizes recursively in gigabytes (base-1024, i.e., GiB).

## Usage

``` r
uk_disk_usage_gb(data_dir = uk_get_data_directory())
```

## Arguments

- data_dir:

  Base data directory (defaults to
  [`uk_get_data_directory()`](https://itsleeds.github.io/uktransit/reference/uk_get_data_directory.md)).

## Value

Numeric scalar giving total size in GB (GiB).
