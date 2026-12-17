# Inspect BODS Unauthenticated Bulk Archive Metadata

Sends `HEAD` requests to the public BODS bulk download endpoints (no API
key required) to check `status`, `last_modified`, and `size_mb` before
downloading multi-GB archives.

## Usage

``` r
uk_bods_bulk_info(feeds = names(bods_bulk_urls()))
```

## Arguments

- feeds:

  Character vector of bulk feed names. Defaults to all 9 public bulk
  feeds: `"gtfs"`, `"timetables_txc"`, `"fares"`, `"disruptions"`,
  `"avl_sirivm"`, `"avl_gtfsrt"`, `"coach_txc"`, `"coach_atco_cif"`, and
  `"catalogue"`.

## Value

A `data.frame` with columns `feed`, `status`, `size_mb`,
`last_modified`, and `url`.
