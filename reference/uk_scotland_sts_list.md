# List Scottish Transport Statistics Workbooks on transport.gov.scot

Scrapes spreadsheet links (`.xlsx`, `.xls`, `.ods`) from the Transport
Scotland *Scottish Transport Statistics* publication page.

## Usage

``` r
uk_scotland_sts_list(year = 2025)
```

## Arguments

- year:

  Publication edition year (default `2025`).

## Value

A `data.frame` with columns `title`, `filename`, and `url`.
