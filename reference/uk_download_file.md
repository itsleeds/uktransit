# Download a File with Retries, Atomic Writes, and Optional ZIP Validation

Streams a remote file to a `.part` temporary file, applies exponential
backoff with jitter on transient HTTP errors (`429`, `500`, `502`,
`503`, `504`) and network glitches, optionally validates ZIP magic bytes
(`PK`), and moves the completed file atomically to `dest_path`.

## Usage

``` r
uk_download_file(
  url,
  dest_path,
  overwrite = FALSE,
  max_tries = 5L,
  throttle_sec = 0,
  timeout = 3600,
  headers = list(),
  check_zip = FALSE,
  quiet = FALSE
)
```

## Arguments

- url:

  Remote URL to download.

- dest_path:

  Local destination file path.

- overwrite:

  Logical; if `FALSE` (default) and a non-empty file already exists at
  `dest_path`, skips downloading and returns `dest_path`.

- max_tries:

  Maximum number of download attempts (default `5L`).

- throttle_sec:

  Optional delay in seconds before starting the request.

- timeout:

  Request timeout in seconds (default `3600`).

- headers:

  Optional named character vector or list of extra HTTP headers.

- check_zip:

  Logical; if `TRUE`, verifies the downloaded file starts with `PK` ZIP
  magic bytes and aborts if an HTML wrapper/error page was saved.

- quiet:

  Logical; suppress progress messages if `TRUE`.

## Value

Invisibly returns `dest_path` as a character string.
