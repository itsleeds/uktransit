# List UK Government Web Archive (UKGWA) Mementos for a URL

Queries the Memento Link timemap on `webarchive.nationalarchives.gov.uk`
and constructs raw `id_` download URLs for each archived snapshot.

## Usage

``` r
uk_ukgwa_mementos(url)
```

## Arguments

- url:

  Original target URL (e.g.
  `"http://naptan.app.dft.gov.uk/DataRequest/Naptan.ashx"`).

## Value

A `data.frame` with columns `timestamp`, `datetime`, `memento_url`, and
`raw_url`.
