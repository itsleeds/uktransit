# Download NPTDR Historical National Timetable Archives (2004–2011)

Downloads annual October snapshots of the National Public Transport Data
Repository (NPTDR, 2004–2011) from the UK Government Web Archive using
the raw `id_` replay modifier so binary ZIP archives are returned
unmodified.

## Usage

``` r
uk_nptdr_download(
  years = 2004:2011,
  dest_dir = uk_get_data_directory("nptdr"),
  overwrite = FALSE,
  throttle_sec = 1
)
```

## Arguments

- years:

  Integer vector of years in `2004:2011` (defaults to all 8 years).

- dest_dir:

  Local directory to save files. Defaults to
  `uk_get_data_directory("nptdr")`.

- overwrite:

  Logical; overwrite existing non-empty files? Defaults to `FALSE`.

- throttle_sec:

  Delay in seconds between downloads (default `1`).

## Value

Invisibly returns a named character vector of downloaded ZIP paths.
