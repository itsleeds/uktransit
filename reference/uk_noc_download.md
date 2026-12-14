# Download National Operator Codes (NOC) Database

Downloads the complete Traveline National Operator Codes (NOC) XML
dataset from
`https://www.travelinedata.org.uk/noc/api/1.0/nocrecords.xml`. No
authentication is required.

## Usage

``` r
uk_noc_download(
  dest_dir = uk_get_data_directory("noc"),
  filename = sprintf("noc_%s.xml", Sys.Date()),
  overwrite = FALSE
)
```

## Arguments

- dest_dir:

  Directory where the downloaded XML file will be saved. Defaults to
  `uk_get_data_directory("noc")`.

- filename:

  Optional output filename. Defaults to `"noc_<YYYY-MM-DD>.xml"`.

- overwrite:

  Logical; overwrite existing non-empty file? Defaults to `FALSE`.

## Value

Invisibly returns the path to the downloaded XML file.
