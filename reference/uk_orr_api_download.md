# Download a Periodic Table from the ORR Data API

Downloads a periodic table from `api.dataportal.orr.gov.uk` in CSV
(`POST /api/data/query`) or JSON (`GET /api/tables/{theme}/{table}`)
format.

## Usage

``` r
uk_orr_api_download(
  theme,
  table,
  format = c("csv", "json"),
  dest_dir = uk_get_data_directory("orr/api"),
  filename = NULL,
  overwrite = FALSE
)
```

## Arguments

- theme:

  ORR API theme name (e.g. `"performance"`, `"usage"`).

- table:

  ORR API table ID (e.g. `"3130a"`, `"3184"`, `"1214"`).

- format:

  Output format: `"csv"` (default) or `"json"`.

- dest_dir:

  Local directory to save the file. Defaults to
  `uk_get_data_directory("orr/api")`.

- filename:

  Optional output filename. Defaults to
  `"orr_<theme>_<table>.<format>"`.

- overwrite:

  Logical; overwrite existing non-empty file? Defaults to `FALSE`.

## Value

Invisibly returns the path to the downloaded file.

## Details

Note: When `format = "csv"`, the ORR API prepends a 1-line metadata
preamble before the CSV column headers (`skip = 1` when reading with
[`readr::read_csv()`](https://readr.tidyverse.org/reference/read_delim.html)),
and uses `[u]`, `[z]`, `[c]` for suppressed/missing values.
