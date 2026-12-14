# Convert a Standard GTFS ZIP Archive to Sorted GTFS-Parquet

Extracts GTFS `.txt` CSV files from `gtfs_zip`, converts each table into
a sorted, ZSTD-compressed Parquet file using DuckDB, optionally encodes
`arrival_time` and `departure_time` (`HH:MM:SS`, including
`>= 24:00:00`) as `INT32` seconds since service-day midnight, and writes
`gtfs_metadata.json`.

## Usage

``` r
uk_gtfs_to_parquet(
  gtfs_zip,
  dest_dir,
  compression = "zstd",
  compression_level = 15L,
  integer_times = TRUE,
  overwrite = FALSE
)
```

## Arguments

- gtfs_zip:

  Path to a GTFS `.zip` archive.

- dest_dir:

  Output directory for `.parquet` files and `gtfs_metadata.json`.

- compression:

  Parquet codec (default `"zstd"`).

- compression_level:

  ZSTD compression level (default `15L`).

- integer_times:

  Logical; if `TRUE` (default), converts `arrival_time` and
  `departure_time` in `stop_times` into `INT32` `arrival_time_sec` and
  `departure_time_sec`.

- overwrite:

  Logical; overwrite existing `gtfs_metadata.json` and `.parquet` files?
  Defaults to `FALSE`.

## Value

Invisibly returns the parsed metadata list.
