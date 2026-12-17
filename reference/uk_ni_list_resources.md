# List Translink (Northern Ireland) Open Data Resources (Experimental)

Queries the OpenDataNI CKAN API (`organization:translink`) without
authentication and returns a data.frame of available datasets and
resources. This Northern Ireland (Translink / OpenDataNI) data source is
optional and experimental.

## Usage

``` r
uk_ni_list_resources(format_filter = NULL)
```

## Arguments

- format_filter:

  Optional character vector of formats to filter by (case-insensitive,
  e.g. `"ZIP"`, `"CSV"`, `"GeoJSON"`).

## Value

A `data.frame` with columns `dataset_slug`, `dataset_title`,
`metadata_modified`, `resource_name`, `format`, `last_modified`, and
`url`.
