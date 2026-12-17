# Search OpenDataNI CKAN Packages (Experimental)

Queries the OpenDataNI CKAN API without authentication and returns a
`data.frame` of matching dataset packages and resources. This Northern
Ireland (Translink / OpenDataNI) data source is optional and
experimental.

## Usage

``` r
uk_ni_search_packages(query = "translink", rows = 100L, format_filter = NULL)
```

## Arguments

- query:

  CKAN search query string (default `"translink"`).

- rows:

  Maximum number of packages to return (default `100L`).

- format_filter:

  Optional character vector of formats to filter by (case-insensitive,
  e.g. `"ZIP"`, `"CSV"`, `"GeoJSON"`).

## Value

A `data.frame` with columns `dataset_slug`, `dataset_title`,
`metadata_modified`, `resource_name`, `format`, `last_modified`, and
`url`.
