# Resolve Downloadable File URLs from an ORR Table Page

Fetches an ORR table landing page and extracts direct `/media/` download
URLs for `.ods`, `.csv`, and `.xlsx` files.

## Usage

``` r
uk_orr_resolve_table_files(page_url)
```

## Arguments

- page_url:

  Full URL to an ORR table page (e.g. from
  [`uk_orr_list_tables()`](https://itsleeds.github.io/uktransit/reference/uk_orr_list_tables.md)).

## Value

Character vector of direct download URLs.
