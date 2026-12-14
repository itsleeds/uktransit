# Download a Regional Archive from the TNDS FTP Server

Downloads a named file (e.g., `"Y.zip"` for Yorkshire) from
`ftp://ftp.tnds.basemap.co.uk/` using `TNDS_USER` and `TNDS_PASS`.

## Usage

``` r
uk_tnds_download(
  remote_file,
  dest_dir = uk_get_data_directory("tnds"),
  user = Sys.getenv("TNDS_USER"),
  pass = Sys.getenv("TNDS_PASS")
)
```

## Arguments

- remote_file:

  Remote path on the TNDS FTP server (e.g., `"Y.zip"`).

- dest_dir:

  Local directory to save the downloaded ZIP archive. Defaults to
  `uk_get_data_directory("tnds")`.

- user:

  Traveline FTP username. Defaults to `Sys.getenv("TNDS_USER")`.

- pass:

  Traveline FTP password. Defaults to `Sys.getenv("TNDS_PASS")`.

## Value

Invisibly returns the path to the downloaded file.
