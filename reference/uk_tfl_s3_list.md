# List Objects in a Public TfL Open Data S3 Bucket

Queries the S3 ListObjectsV2 XML API on `s3-eu-west-1.amazonaws.com` for
one of TfL's public data buckets (`"crowding"`, `"cycling"`, `"roads"`,
`"timetables"`). Properly URL-encodes keys (including filenames with
trailing spaces such as `Journeys_2025_2026 .csv`).

## Usage

``` r
uk_tfl_s3_list(
  bucket = c("crowding", "cycling", "roads", "timetables"),
  prefix = ""
)
```

## Arguments

- bucket:

  One of `"crowding"`, `"cycling"`, `"roads"`, or `"timetables"`.

- prefix:

  Optional S3 key prefix (e.g. `"NUMBAT/"`, `"Network Demand/"`).

## Value

A `data.frame` with columns `key`, `size`, `last_modified`, and `url`.
