# Download Files from a Public TfL S3 Bucket

Lists objects via
[`uk_tfl_s3_list()`](https://itsleeds.github.io/uktransit/reference/uk_tfl_s3_list.md)
and downloads matching files into `dest_dir`, preserving S3 key
subdirectories.

## Usage

``` r
uk_tfl_s3_download(
  bucket = c("crowding", "cycling", "roads", "timetables"),
  prefix = "",
  pattern = NULL,
  dest_dir = uk_get_data_directory(fs::path("tfl", bucket)),
  overwrite = FALSE,
  throttle_sec = 0.1
)
```

## Arguments

- bucket:

  One of `"crowding"`, `"cycling"`, `"roads"`, or `"timetables"`.

- prefix:

  Optional S3 key prefix (e.g. `"NUMBAT/"`).

- pattern:

  Optional regular expression matched against `key`.

- dest_dir:

  Local destination directory. Defaults to
  `uk_get_data_directory(fs::path("tfl", bucket))`.

- overwrite:

  Logical; overwrite existing non-empty files? Defaults to `FALSE`.

- throttle_sec:

  Delay in seconds between downloads (default `0.1`).

## Value

Invisibly returns a character vector of downloaded file paths.
