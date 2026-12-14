# List Resources in a London Datastore Package

Queries `https://data.london.gov.uk/api/action/package_show?id=<id>` and
returns a `data.frame` of available resource files.

## Usage

``` r
uk_london_datastore_resources(id)
```

## Arguments

- id:

  Package slug or 5-character Datastore ID (e.g. `"ep8ow"`, `"em8qy"`).

## Value

A `data.frame` with columns `resource_id`, `title`, `format`, `url`, and
`file_size`.
