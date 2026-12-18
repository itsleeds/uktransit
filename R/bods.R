bods_bulk_urls <- function() {
  c(
    gtfs = "https://data.bus-data.dft.gov.uk/timetable/download/gtfs-file/all/",
    timetables_txc = "https://data.bus-data.dft.gov.uk/timetable/download/bulk_archive",
    fares = "https://data.bus-data.dft.gov.uk/fares/download/bulk_archive",
    disruptions = "https://data.bus-data.dft.gov.uk/disruptions/download/bulk_archive",
    avl_sirivm = "https://data.bus-data.dft.gov.uk/avl/download/bulk_archive",
    avl_gtfsrt = "https://data.bus-data.dft.gov.uk/avl/download/gtfsrt",
    coach_txc = "https://coach.bus-data.dft.gov.uk/TxC-2.4.zip",
    coach_atco_cif = "https://coach.bus-data.dft.gov.uk/ATCO-CIF.zip",
    data_catalogue = "https://data.bus-data.dft.gov.uk/catalogue/"
  )
}

#' List Available BODS Regional GTFS Feed Identifiers
#'
#' Returns the valid region identifiers accepted by `uk_bods_download_gtfs()` at
#' `https://data.bus-data.dft.gov.uk/timetable/download/gtfs-file/<region>/`.
#'
#' @return Character vector of region slugs.
#' @export
uk_bods_gtfs_regions <- function() {
  c(
    "all",
    "yorkshire",
    "london",
    "north_east",
    "north_west",
    "west_midlands",
    "east_midlands",
    "east_anglia",
    "south_east",
    "south_west",
    "wales",
    "scotland"
  )
}

#' Inspect BODS Unauthenticated Bulk Archive Metadata
#'
#' Sends `HEAD` requests to the public BODS bulk download endpoints (no API key
#' required) to check `status`, `last_modified`, and `size_mb` before
#' downloading multi-GB archives.
#'
#' @param feeds Character vector of bulk feed names. Defaults to all 9 public
#'   bulk feeds: `"gtfs"`, `"timetables_txc"`, `"fares"`, `"disruptions"`,
#'   `"avl_sirivm"`, `"avl_gtfsrt"`, `"coach_txc"`, `"coach_atco_cif"`, and
#'   `"data_catalogue"`.
#'
#' @return A `data.frame` with columns `feed`, `status`, `size_mb`,
#'   `last_modified`, and `url`.
#' @export
uk_bods_bulk_info <- function(feeds = names(bods_bulk_urls())) {
  urls <- bods_bulk_urls()
  feeds <- match.arg(feeds, choices = names(urls), several.ok = TRUE)

  rows <- lapply(feeds, function(f) {
    u <- unname(urls[f])
    resp <- httr2::request(u) |>
      httr2::req_method("HEAD") |>
      httr2::req_user_agent(uk_user_agent()) |>
      httr2::req_error(is_error = function(resp) FALSE) |>
      httr2::req_perform()

    cl <- httr2::resp_header(resp, "content-length")
    size_mb <- if (!is.null(cl)) round(as.numeric(cl) / 1024^2, 2) else NA_real_
    lm <- httr2::resp_header(resp, "last-modified") %||% NA_character_

    data.frame(
      feed = f,
      status = httr2::resp_status(resp),
      size_mb = size_mb,
      last_modified = lm,
      url = u,
      stringsAsFactors = FALSE
    )
  })

  do.call(rbind, rows)
}

#' Download a Public BODS Bulk Archive
#'
#' Downloads one of the unauthenticated Bus Open Data Service (BODS) bulk ZIP
#' archives. No API key is required for bulk downloads. Handles HTTP 302
#' redirects to signed CloudFront URLs and validates ZIP magic bytes.
#'
#' @param feed One of `"gtfs"`, `"timetables_txc"`, `"fares"`, `"disruptions"`,
#'   `"avl_sirivm"`, `"avl_gtfsrt"`, `"coach_txc"`, `"coach_atco_cif"`, or
#'   `"data_catalogue"`.
#' @param dest_dir Directory where the ZIP file will be saved. Defaults to
#'   `uk_get_data_directory("bods")`.
#' @param filename Optional output filename. Defaults to
#'   `"bods_<feed>_<YYYY-MM-DD>.zip"`.
#' @param overwrite Logical; overwrite existing non-empty file? Defaults to `FALSE`.
#'
#' @return Invisibly returns the path to the downloaded ZIP file.
#' @export
uk_bods_download_bulk <- function(
  feed = c("gtfs", "timetables_txc", "fares", "disruptions", "avl_sirivm", "avl_gtfsrt", "coach_txc", "coach_atco_cif", "data_catalogue"),
  dest_dir = uk_get_data_directory("bods"),
  filename = NULL,
  overwrite = FALSE
) {
  feed <- match.arg(feed)
  urls <- bods_bulk_urls()
  url <- unname(urls[feed])

  if (is.null(filename)) {
    filename <- sprintf("bods_%s_%s.zip", feed, Sys.Date())
  }
  dest_path <- fs::path(dest_dir, filename)
  uk_download_file(url = url, dest_path = dest_path, overwrite = overwrite, check_zip = TRUE)
}

#' Download a BODS Regional or National GTFS Archive
#'
#' Downloads an unauthenticated GTFS ZIP feed for `"all"` of GB or a specific
#' region from `https://data.bus-data.dft.gov.uk/timetable/download/gtfs-file/<region>/`.
#' Note that these streaming endpoints do not return `Content-Length` on `HEAD`.
#'
#' @param region One of `uk_bods_gtfs_regions()` (default `"all"`).
#' @param dest_dir Directory where the ZIP file will be saved. Defaults to
#'   `uk_get_data_directory("bods/gtfs")`.
#' @param filename Optional output filename. Defaults to
#'   `"bods_gtfs_<region>_<YYYY-MM-DD>.zip"`.
#' @param overwrite Logical; overwrite existing non-empty file? Defaults to `FALSE`.
#'
#' @return Invisibly returns the path to the downloaded ZIP file.
#' @export
uk_bods_download_gtfs <- function(
  region = "all",
  dest_dir = uk_get_data_directory("bods/gtfs"),
  filename = NULL,
  overwrite = FALSE
) {
  region <- match.arg(region, choices = uk_bods_gtfs_regions())
  url <- sprintf("https://data.bus-data.dft.gov.uk/timetable/download/gtfs-file/%s/", region)
  if (is.null(filename)) {
    filename <- sprintf("bods_gtfs_%s_%s.zip", region, Sys.Date())
  }
  dest_path <- fs::path(dest_dir, filename)
  uk_download_file(url = url, dest_path = dest_path, overwrite = overwrite, check_zip = TRUE)
}

#' Query the Authenticated BODS REST API v1
#'
#' Queries `https://data.bus-data.dft.gov.uk/api/v1/<endpoint>/` using a BODS
#' API key stored in the `BODS_API_KEY` environment variable. Required for
#' operator/region metadata queries (including filtering coaches or individual
#' datasets).
#'
#' @param endpoint API endpoint path, e.g. `"dataset"`, `"fares/dataset"`, or
#'   `"datafeed"`.
#' @param ... Additional query parameters passed to `httr2::req_url_query()`.
#' @param api_key BODS API key. Defaults to `Sys.getenv("BODS_API_KEY")`.
#'
#' @return Parsed JSON list (or raw XML response for `"datafeed"`).
#' @export
uk_bods_api_get <- function(endpoint = "dataset", ..., api_key = Sys.getenv("BODS_API_KEY")) {
  if (!nzchar(api_key)) {
    cli::cli_abort(
      "Missing BODS API key. Set {.envvar BODS_API_KEY} in {.file .Renviron} or pass {.arg api_key}."
    )
  }

  url <- sprintf("https://data.bus-data.dft.gov.uk/api/v1/%s/", sub("^/|/$", "", endpoint))
  resp <- httr2::request(url) |>
    httr2::req_url_query(api_key = api_key, ...) |>
    httr2::req_user_agent(uk_user_agent()) |>
    httr2::req_perform()

  ct <- httr2::resp_content_type(resp)
  if (grepl("json", ct, ignore.case = TRUE)) {
    httr2::resp_body_json(resp)
  } else {
    httr2::resp_body_string(resp)
  }
}
