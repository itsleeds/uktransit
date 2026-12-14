# Reconstruct a Standard GTFS ZIP Archive from GTFS-Parquet

Losslessly exports a GTFS-Parquet directory created by
[`uk_gtfs_to_parquet()`](https://itsleeds.github.io/uktransit/reference/uk_gtfs_to_parquet.md)
back into standard GTFS `.txt` CSV files (formatting `arrival_time_sec`
and `departure_time_sec` back into `HH:MM:SS`) and writes a standard
GTFS `.zip` archive.

## Usage

``` r
uk_parquet_to_gtfs(parquet_dir, dest_zip, overwrite = FALSE)
```

## Arguments

- parquet_dir:

  Directory containing GTFS `.parquet` files.

- dest_zip:

  Destination `.zip` file path.

- overwrite:

  Logical; overwrite existing `dest_zip`? Defaults to `FALSE`.

## Value

Invisibly returns `dest_zip`.
