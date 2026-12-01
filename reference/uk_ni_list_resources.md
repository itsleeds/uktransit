# List Translink (Northern Ireland) Open Data Resources

Queries the OpenDataNI CKAN API (`organization:translink`) without
authentication and returns a data.frame of available datasets and
resources.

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

## Details

Dynamically resolving URLs via CKAN is important because Translink keeps
static dataset slugs (e.g., `nir20160126v2`) while changing resource
filenames on every timetable release.
