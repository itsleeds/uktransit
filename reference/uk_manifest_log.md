# Append a Download Event to MANIFEST.tsv

Records downloaded or attempted dataset files in a tab-separated
manifest under `data_dir`.

## Usage

``` r
uk_manifest_log(
  source,
  dataset,
  url,
  path,
  status = "ok",
  note = "",
  data_dir = uk_get_data_directory()
)
```

## Arguments

- source:

  Source identifier (e.g. `"orr"`, `"govuk"`, `"nptdr"`).

- dataset:

  Dataset/table identifier.

- url:

  Source URL.

- path:

  Local file path (or `NA_character_` on failure).

- status:

  Status string such as `"ok"`, `"skipped"`, or `"error"`.

- note:

  Optional diagnostic note.

- data_dir:

  Base data directory (defaults to
  [`uk_get_data_directory()`](https://itsleeds.github.io/uktransit/reference/uk_get_data_directory.md)).

## Value

Invisibly returns the path to `MANIFEST.tsv`.
