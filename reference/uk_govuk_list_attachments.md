# List Downloadable Attachments for a GOV.UK Statistical Dataset

Queries the unauthenticated GOV.UK Content API
(`https://www.gov.uk/api/content/<path>`) and extracts all downloadable
file attachments (`details$attachments`), avoiding brittle HTML scraping
when `assets.publishing.service.gov.uk` media hashes change.

## Usage

``` r
uk_govuk_list_attachments(slug)
```

## Arguments

- slug:

  Either a short key from
  [`uk_dft_slugs()`](https://itsleeds.github.io/uktransit/reference/uk_dft_slugs.md)
  (e.g. `"bus"`, `"lrt"`, `"nts03"`) or a full GOV.UK content path.

## Value

A `data.frame` with columns `title`, `filename`, `content_type`,
`file_size`, `url`, and `updated_at`.
