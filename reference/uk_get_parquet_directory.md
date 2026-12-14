# Get the uktransit Parquet / Silver Directory

Returns the directory where converted Parquet files and integrated
Silver databases are stored. Checks `UKTRANSIT_PARQUET_DIRECTORY` and
falls back to `fs::path(uk_get_data_directory(), "parquet")` when unset.

## Usage

``` r
uk_get_parquet_directory(subdir = NULL)
```

## Arguments

- subdir:

  Optional subdirectory name(s) appended to the base Parquet directory
  (e.g. `"gtfs_parquet"`, `"publication"`).

## Value

Character string path to the Parquet directory (or subdirectory).
