# Default User-Agent for uktransit Requests

Returns a descriptive User-Agent string
(`"uktransit/0.1 (+https://github.com/itsleeds/uktransit)"`). Using a
descriptive package User-Agent avoids HTTP 403 rejections from hosts
such as Zenodo that block generic browser User-Agent strings.

## Usage

``` r
uk_user_agent()
```

## Value

Character scalar User-Agent string.
