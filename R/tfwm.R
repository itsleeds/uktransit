tfwm_feed_urls <- function() {
  c(
    gtfs = "http://api.tfwm.org.uk/gtfs/tfwm_gtfs.zip",
    trip_updates = "http://api.tfwm.org.uk/gtfs/trip_updates"
  )
}

tfwm_feed_url <- function(feed, app_id, app_key) {
  u <- httr2::url_parse(unname(tfwm_feed_urls()[[feed]]))
  u$query <- list(app_id = app_id, app_key = app_key)
  httr2::url_build(u)
}

#' Download Transport for West Midlands (TfWM) API Portal Feeds
#'
#' Downloads GTFS schedule and GTFS-RT trip-update snapshots from the
#' Transport for West Midlands API portal (`http://api.tfwm.org.uk/gtfs/`).
#' Requests are authenticated with the `app_id` and `app_key` application
#' credentials issued when registering at <https://api-portal.tfwm.org.uk/>.
#'
#' Note that the portal is currently served over plain HTTP (its TLS
#' certificate covers `*.itoworld.com` but not the API hostname), so
#' credentials travel unencrypted in the query string. TfWM also announces
#' that a new API version with new credentials will replace the current ones
#' in 2027.
#'
#' @param feeds Character vector of feed keys from `c("gtfs",
#'   "trip_updates")`. `"gtfs"` is the complete West Midlands GTFS schedule
#'   ZIP; `"trip_updates"` is a GTFS-RT protobuf snapshot of current vehicle
#'   positions.
#' @param dest_dir Local directory to save files. Defaults to
#'   `uk_get_data_directory("tfwm")`.
#' @param app_id TfWM application ID. Defaults to `Sys.getenv("TFWM_APP_ID")`.
#' @param app_key TfWM application key. Defaults to `Sys.getenv("TFWM_APP_KEY")`.
#' @param overwrite Logical; overwrite existing non-empty files? Defaults to `FALSE`.
#'
#' @return Invisibly returns a named character vector of downloaded file
#'   paths (named by feed key).
#' @export
uk_tfwm_download <- function(
  feeds = names(tfwm_feed_urls()),
  dest_dir = uk_get_data_directory("tfwm"),
  app_id = Sys.getenv("TFWM_APP_ID"),
  app_key = Sys.getenv("TFWM_APP_KEY"),
  overwrite = FALSE
) {
  urls <- tfwm_feed_urls()
  feeds <- match.arg(feeds, choices = names(urls), several.ok = TRUE)

  if (!nzchar(app_id) || !nzchar(app_key)) {
    cli::cli_abort(
      "Missing TfWM API credentials. Set {.envvar TFWM_APP_ID} and {.envvar TFWM_APP_KEY} in {.file .Renviron}."
    )
  }

  out <- character()
  for (f in feeds) {
    u <- tfwm_feed_url(f, app_id, app_key)
    is_zip <- grepl("\\.zip$", urls[[f]], ignore.case = TRUE)
    dest_path <- fs::path(dest_dir, sprintf("tfwm_%s_%s%s", f, Sys.Date(), if (is_zip) ".zip" else ".pb"))
    uk_download_file(
      url = u,
      dest_path = dest_path,
      overwrite = overwrite,
      check_zip = is_zip
    )
    out[f] <- as.character(dest_path)
  }
  invisible(out)
}