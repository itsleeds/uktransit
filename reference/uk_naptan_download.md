# Download NaPTAN Stop Locations

Downloads National Public Transport Access Nodes (NaPTAN) stop locations
from the DfT NaPTAN v1 API
(`https://naptan.api.dft.gov.uk/v1/access-nodes`). No authentication is
required. Note that `naptan.api.dft.gov.uk` rejects HTTP `HEAD` requests
(HTTP 405), so downloads stream directly via `GET`.

## Usage

``` r
uk_naptan_download(
  dest_dir = uk_get_data_directory("naptan"),
  atco_area_codes = NULL,
  format = c("csv", "xml"),
  filename = NULL,
  overwrite = FALSE
)
```

## Arguments

- dest_dir:

  Directory where the downloaded file will be saved. Defaults to
  `uk_get_data_directory("naptan")`.

- atco_area_codes:

  Optional character vector of 3-digit ATCO area codes (e.g., `"450"`
  for West Yorkshire). If `NULL` (default), downloads the full Great
  Britain dataset (~102 MB CSV).

- format:

  Output format: `"csv"` (default) or `"xml"`.

- filename:

  Optional output filename. Defaults to a date-stamped name such as
  `"naptan_all_2026-12-01.csv"` or `"naptan_450_2026-12-01.csv"`.

- overwrite:

  Logical; overwrite existing non-empty file? Defaults to `FALSE`.

## Value

Invisibly returns the path to the downloaded file.
