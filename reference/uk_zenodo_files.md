# List Files Attached to a Zenodo Record

Queries `https://zenodo.org/api/records/<record_id>` using
[`uk_user_agent()`](https://itsleeds.github.io/uktransit/reference/uk_user_agent.md)
and returns file metadata including sizes, MD5 checksums, and direct
content download URLs.

## Usage

``` r
uk_zenodo_files(record_id)
```

## Arguments

- record_id:

  Numeric or character Zenodo record ID (e.g. `"14779119"`).

## Value

A `data.frame` with columns `key`, `size`, `checksum`, and `url`.
