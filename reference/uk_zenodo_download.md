# Download Files from a Zenodo Record

Resolves files via
[`uk_zenodo_files()`](https://itsleeds.github.io/uktransit/reference/uk_zenodo_files.md),
downloads them to `dest_dir`, and verifies MD5 checksums when provided
by Zenodo.

## Usage

``` r
uk_zenodo_download(
  record_id,
  files = NULL,
  dest_dir = uk_get_data_directory(fs::path("zenodo", as.character(record_id))),
  overwrite = FALSE,
  verify_md5 = TRUE,
  throttle_sec = 0.5
)
```

## Arguments

- record_id:

  Numeric or character Zenodo record ID.

- files:

  Optional character vector of file `key` names (or regex when a single
  string not matching exact keys). If `NULL`, downloads all files.

- dest_dir:

  Local directory to save files. Defaults to
  `uk_get_data_directory(fs::path("zenodo", as.character(record_id)))`.

- overwrite:

  Logical; overwrite existing non-empty files? Defaults to `FALSE`.

- verify_md5:

  Logical; verify MD5 checksum when `md5:...` metadata is available?
  Defaults to `TRUE`.

- throttle_sec:

  Delay in seconds between downloads (default `0.5`).

## Value

Invisibly returns a character vector of downloaded file paths.
