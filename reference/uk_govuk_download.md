# Download Attachments from a GOV.UK Statistical Dataset

Resolves current attachment URLs via
[`uk_govuk_list_attachments()`](https://itsleeds.github.io/uktransit/reference/uk_govuk_list_attachments.md)
and downloads matching files into `dest_dir`.

## Usage

``` r
uk_govuk_download(
  slug,
  pattern = NULL,
  dest_dir = NULL,
  overwrite = FALSE,
  throttle_sec = 0.2
)
```

## Arguments

- slug:

  Short key from
  [`uk_dft_slugs()`](https://itsleeds.github.io/uktransit/reference/uk_dft_slugs.md)
  or GOV.UK path.

- pattern:

  Optional regular expression matched against `filename` (e.g.
  `"^bus01\\.ods$"`). If `NULL`, downloads all attachments.

- dest_dir:

  Local directory to save downloaded files. Defaults to
  `uk_get_data_directory(fs::path("dft", key))`.

- overwrite:

  Logical; overwrite existing non-empty files? Defaults to `FALSE`.

- throttle_sec:

  Delay in seconds between file downloads (default `0.2`).

## Value

Invisibly returns a character vector of downloaded file paths.
