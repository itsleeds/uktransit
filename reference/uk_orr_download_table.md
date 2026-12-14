# Download Static Statistical Table(s) from the ORR Data Portal

Resolves and downloads static ODS/CSV/XLSX tables from
`dataportal.orr.gov.uk`.

## Usage

``` r
uk_orr_download_table(
  table_id,
  dest_dir = uk_get_data_directory("orr/tables"),
  overwrite = FALSE,
  throttle_sec = 0.3
)
```

## Arguments

- table_id:

  Table ID(s) such as `"1415"`, `"1595"`, `"1220"`, or `"all"` to
  download all tables listed on the ORR sitemap.

- dest_dir:

  Local directory to save files. Defaults to
  `uk_get_data_directory("orr/tables")`.

- overwrite:

  Logical; overwrite existing non-empty files? Defaults to `FALSE`.

- throttle_sec:

  Delay in seconds between page/file requests (default `0.3`).

## Value

Invisibly returns a character vector of downloaded file paths.
