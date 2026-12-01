# Authenticate with the National Rail Data Portal (NRDP)

Obtains a short-lived authentication token from
`https://opendata.nationalrail.co.uk/authenticate` using credentials
stored in `NRDP_USER` and `NRDP_PASS`.

## Usage

``` r
uk_rail_authenticate(
  user = Sys.getenv("NRDP_USER"),
  pass = Sys.getenv("NRDP_PASS")
)
```

## Arguments

- user:

  NRDP account email/username. Defaults to `Sys.getenv("NRDP_USER")`.

- pass:

  NRDP password. Defaults to `Sys.getenv("NRDP_PASS")`.

## Value

Character string containing the `X-Auth-Token` value.

## Details

Note: NRDP accounts expire automatically if unused for more than 1
month. Running scheduled HASP downloads at least monthly prevents
expiry.
