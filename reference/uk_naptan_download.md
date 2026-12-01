# Download NaPTAN Stop Locations

Downloads National Public Transport Access Nodes (NaPTAN) stop locations
from the DfT NaPTAN v1 API
(`https://naptan.api.dft.gov.uk/v1/access-nodes`). No authentication is
required.

## Usage

``` r
uk_naptan_download(
  dest_dir = tempdir(),
  atco_area_codes = NULL,
  format = c("csv", "xml"),
  filename = NULL
)
```

## Arguments

- dest_dir:

  Directory where the downloaded file will be saved.

- atco_area_codes:

  Optional character vector of 3-digit ATCO area codes (e.g., `"450"`
  for West Yorkshire). If `NULL` (default), downloads the full Great
  Britain dataset (~97 MB CSV).

- format:

  Output format: `"csv"` (default) or `"xml"`.

- filename:

  Optional output filename. Defaults to a date-stamped name such as
  `"naptan_2026-12-01.csv"` or `"naptan_450_2026-12-01.csv"`.

## Value

Invisibly returns the path to the downloaded file.
