# Inspect NOC XML Metadata and Table Counts

Reads a downloaded NOC XML file and returns the generation timestamp and
record counts for each top-level table.

## Usage

``` r
uk_noc_summary(path)
```

## Arguments

- path:

  Path to a downloaded `nocrecords.xml` file.

## Value

A list with `generation_date` and a data.frame `tables` of table names
and record counts.
