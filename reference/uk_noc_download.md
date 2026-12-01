# Download National Operator Codes (NOC) Database

Downloads the complete Traveline National Operator Codes (NOC) XML
dataset from
`https://www.travelinedata.org.uk/noc/api/1.0/nocrecords.xml`. No
authentication is required.

## Usage

``` r
uk_noc_download(
  dest_dir = tempdir(),
  filename = sprintf("noc_%s.xml", Sys.Date())
)
```

## Arguments

- dest_dir:

  Directory where the downloaded XML file will be saved.

- filename:

  Optional output filename. Defaults to `"noc_<YYYY-MM-DD>.xml"`.

## Value

Invisibly returns the path to the downloaded XML file.
