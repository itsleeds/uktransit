# Query the Authenticated BODS REST API v1

Queries `https://data.bus-data.dft.gov.uk/api/v1/<endpoint>/` using a
BODS API key stored in the `BODS_API_KEY` environment variable. Required
for operator/region metadata queries (including filtering coaches or
individual datasets).

## Usage

``` r
uk_bods_api_get(
  endpoint = "dataset",
  ...,
  api_key = Sys.getenv("BODS_API_KEY")
)
```

## Arguments

- endpoint:

  API endpoint path, e.g. `"dataset"`, `"fares/dataset"`, or
  `"datafeed"`.

- ...:

  Additional query parameters passed to
  [`httr2::req_url_query()`](https://httr2.r-lib.org/reference/req_url.html).

- api_key:

  BODS API key. Defaults to `Sys.getenv("BODS_API_KEY")`.

## Value

Parsed JSON list (or raw XML response for `"datafeed"`).
