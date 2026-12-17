# Download Resources for an OpenDataNI CKAN Package (Experimental)

Optional/experimental helper that resolves resources via `package_show`
on `admin.opendatani.gov.uk` and downloads them to `dest_dir`.
Per-resource errors (such as Cloudflare WAF HTTP 403 blocks on certain
Translink timetable ZIPs) are caught and reported as warnings so
remaining resources still download cleanly.

## Usage

``` r
uk_ni_download_package(
  slug,
  dest_dir = uk_get_data_directory(fs::path("ni/opendatani", slug)),
  format_filter = NULL,
  overwrite = FALSE
)
```

## Arguments

- slug:

  OpenDataNI package slug (e.g. `"translink-bus-stop-list"`).

- dest_dir:

  Directory where files will be saved. Defaults to
  `uk_get_data_directory(fs::path("ni/opendatani", slug))`.

- format_filter:

  Optional character vector of formats to include.

- overwrite:

  Logical; overwrite existing non-empty files? Defaults to `FALSE`.

## Value

Invisibly returns a character vector of successfully downloaded file
paths.
