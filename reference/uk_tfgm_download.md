# Download TfGM (Greater Manchester) Open Data Feeds

Downloads unauthenticated Transport for Greater Manchester (TfGM) GTFS,
Metrolink GIS, bus route GIS, Bee Network, and accessibility feeds from
`odata.tfgm.com`.

## Usage

``` r
uk_tfgm_download(
  feeds = names(tfgm_feed_urls()),
  dest_dir = uk_get_data_directory("tfgm"),
  overwrite = FALSE
)
```

## Arguments

- feeds:

  Character vector of feed keys from
  `c("gtfs", "metrolink_map", "bus_route_maps", "bee_network", "gmal_latest", "gmpte_cif", "metrolink_fares", "metrolink_facilities")`.

- dest_dir:

  Local directory to save files. Defaults to
  `uk_get_data_directory("tfgm")`.

- overwrite:

  Logical; overwrite existing non-empty files? Defaults to `FALSE`.

## Value

Invisibly returns a named character vector of downloaded file paths.
