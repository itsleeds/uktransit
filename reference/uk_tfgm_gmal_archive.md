# Download TfGM Greater Manchester Accessibility Levels (GMAL) Historical Archive

Queries `data.gov.uk` CKAN (`gm-accessibility-levels`) to discover all
monthly GMAL ZIP snapshots (May 2014–present) and downloads them to
`dest_dir`.

## Usage

``` r
uk_tfgm_gmal_archive(
  dest_dir = uk_get_data_directory("tfgm/gmal_archive"),
  overwrite = FALSE,
  throttle_sec = 0.5
)
```

## Arguments

- dest_dir:

  Local directory to save archive ZIPs. Defaults to
  `uk_get_data_directory("tfgm/gmal_archive")`.

- overwrite:

  Logical; overwrite existing non-empty files? Defaults to `FALSE`.

- throttle_sec:

  Delay in seconds between downloads (default `0.5`).

## Value

Invisibly returns a character vector of downloaded file paths.
