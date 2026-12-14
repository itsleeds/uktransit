# List Static Statistical Tables on the ORR Data Portal

Parses `https://dataportal.orr.gov.uk/about-this-site/sitemap` to list
all Office of Rail and Road (ORR) statistical table pages without
hardcoding volatile `/media/<id>/` hashes.

## Usage

``` r
uk_orr_list_tables()
```

## Value

A `data.frame` with columns `table_id`, `title`, and `page_url`.
