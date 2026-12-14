# Download National Public Transport Gazetteer (NPTG)

Downloads the DfT National Public Transport Gazetteer (NPTG) either as
the complete XML archive (`"xml"`, ~55 MB) or the localities table
(`"csv"`, ~5 MB). No authentication is required. Note that
`naptan.api.dft.gov.uk` rejects HTTP `HEAD` requests (HTTP 405).

## Usage

``` r
uk_nptg_download(
  format = c("xml", "csv"),
  dest_dir = uk_get_data_directory("nptg"),
  filename = NULL,
  overwrite = FALSE
)
```

## Arguments

- format:

  Output format: `"xml"` (default) or `"csv"`.

- dest_dir:

  Directory where the downloaded file will be saved. Defaults to
  `uk_get_data_directory("nptg")`.

- filename:

  Optional output filename. Defaults to `"nptg_<YYYY-MM-DD>.xml"` or
  `"nptg_localities_<YYYY-MM-DD>.csv"`.

- overwrite:

  Logical; overwrite existing non-empty file? Defaults to `FALSE`.

## Value

Invisibly returns the path to the downloaded file.
