# uktransit

Programmatic access and archiving for UK public transport timetable and
reference datasets, developed as part of the **SCRAPE** (Systematic
Collection and Research of APIs for Public Evidence) project.

## Target Data Sources

- **NaPTAN** (National Public Transport Access Nodes) — stop locations
  (API & bulk CSV/XML)
- **NOC** (National Operator Codes) — operator reference database (flat
  file)
- **BODS** (Bus Open Data Service) — timetables (TransXChange & GTFS),
  fares (NeTEx), disruptions, locations, coaches
- **TNDS** (Traveline National Dataset) — regional TransXChange
  timetables via FTP
- **National Rail Data Portal** — heavy rail CIF timetables & fares
- **Northern Ireland (Translink / OpenDataNI)** — open public transport
  datasets

## Relationship with `UK2GTFS`

`uktransit` handles **data discovery, authentication, downloading, and
archiving** with a lightweight dependency footprint. It lists
[`UK2GTFS`](https://github.com/itsleeds/UK2GTFS) in `Suggests` so that:

- `uktransit` can be installed and deployed on archiving servers (e.g.,
  HASP) without heavy geospatial/conversion dependencies, and can be
  submitted to CRAN independently.
- Optional conversion helpers can hand downloaded snapshots directly to
  `UK2GTFS` when it is installed.

## Status

Early spike / prototyping phase. See open pull requests for endpoint
discovery findings and prototype downloaders.
