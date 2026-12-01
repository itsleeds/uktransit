# List Files on the Traveline National Dataset (TNDS) FTP Server

Connects to `ftp://ftp.tnds.basemap.co.uk/` using credentials from
`TNDS_USER` and `TNDS_PASS` environment variables and lists available
regional TransXChange archives.

## Usage

``` r
uk_tnds_list(
  path = "",
  user = Sys.getenv("TNDS_USER"),
  pass = Sys.getenv("TNDS_PASS")
)
```

## Arguments

- path:

  Optional subdirectory on the FTP server (e.g. `""` for root or
  `"TNDSV2.5/"`).

- user:

  Traveline FTP username. Defaults to `Sys.getenv("TNDS_USER")`.

- pass:

  Traveline FTP password. Defaults to `Sys.getenv("TNDS_PASS")`.

## Value

Character vector of file/directory names on the FTP server.
