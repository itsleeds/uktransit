# Download a Dataset from the NISRA PxStat Open API

Downloads a tidy CSV matrix from `https://ws-data.nisra.gov.uk/` without
authentication (e.g. `"JOURMONTH"`, `"BUSFUEL"`, `"NIMDM17T5"`).

## Usage

``` r
uk_nisra_download(
  matrix,
  dest_dir = uk_get_data_directory("ni/nisra"),
  filename = NULL,
  overwrite = FALSE
)
```

## Arguments

- matrix:

  NISRA PxStat matrix code (e.g. `"JOURMONTH"`).

- dest_dir:

  Local directory to save files. Defaults to
  `uk_get_data_directory("ni/nisra")`.

- filename:

  Optional output filename. Defaults to `"nisra_<matrix>.csv"`.

- overwrite:

  Logical; overwrite existing non-empty file? Defaults to `FALSE`.

## Value

Invisibly returns the path to the downloaded CSV file.
