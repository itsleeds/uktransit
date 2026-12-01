bods_bulk_urls <- function() {
  c(
    gtfs = "https://data.bus-data.dft.gov.uk/timetable/download/gtfs-file/all/",
    timetables_txc = "https://data.bus-data.dft.gov.uk/timetable/download/bulk_archive",
    fares = "https://data.bus-data.dft.gov.uk/fares/download/bulk_archive",
    disruptions = "https://data.bus-data.dft.gov.uk/disruptions/download/bulk_archive",
    avl_sirivm = "https://data.bus-data.dft.gov.uk/avl/download/bulk_archive",
    avl_gtfsrt = "https://data.bus-data.dft.gov.uk/avl/download/gtfsrt"
  )
}

#' Inspect BODS Unauthenticated Bulk Archive Metadata
#'
#' Sends `HEAD` requests to the public BODS bulk download endpoints (no API key
#' required) to check `status`, `last_modified`, and `size_mb` before
#' downloading multi-GB archives.
#'
#' @param feeds Character vector of bulk feed names. Defaults to all 6 public
#'   bulk feeds: `"gtfs"`, `"timetables_txc"`, `"fares"`, `"disruptions"`,
#'   `"avl_sirivm"`, and `"avl_gtfsrt"`.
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
      httr2::req_user_agent("uktransit (https://github.com/itsleeds/uktransit)") |>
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
#' archives. No API key is required for bulk downloads.
#'
#' @param feed One of `"gtfs"`, `"timetables_txc"`, `"fares"`, `"disruptions"`,
#'   `"avl_sirivm"`, or `"avl_gtfsrt"`.
#' @param dest_dir Directory where the ZIP file will be saved.
#' @param filename Optional output filename. Defaults to
#'   `"bods_<feed>_<YYYY-MM-DD>.zip"`.
#'
#' @return Invisibly returns the path to the downloaded ZIP file.
#' @export
uk_bods_download_bulk <- function(
  feed = c("gtfs", "timetables_txc", "fares", "disruptions", "avl_sirivm", "avl_gtfsrt"),
  dest_dir = tempdir(),
  filename = NULL
) {
  feed <- match.arg(feed)
  urls <- bods_bulk_urls()
  url <- unname(urls[feed])
  fs::dir_create(dest_dir)

  if (is.null(filename)) {
    filename <- sprintf("bods_%s_%s.zip", feed, Sys.Date())
  }
  dest_path <- fs::path(dest_dir, filename)

  cli::cli_inform("Downloading BODS bulk {.val {feed}} to {.path {dest_path}}...")
  httr2::request(url) |>
    httr2::req_user_agent("uktransit (https://github.com/itsleeds/uktransit)") |>
    httr2::req_perform(path = dest_path)

  size_mb <- round(as.numeric(fs::file_size(dest_path)) / 1024^2, 2)
  cli::cli_inform("Saved {.path {dest_path}} ({size_mb} MB).")
  invisible(dest_path)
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
    httr2::req_user_agent("uktransit (https://github.com/itsleeds/uktransit)") |>
    httr2::req_perform()

  ct <- httr2::resp_content_type(resp)
  if (grepl("json", ct, ignore.case = TRUE)) {
    httr2::resp_body_json(resp)
  } else {
    httr2::resp_body_string(resp)
  }
}
