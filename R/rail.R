#' Authenticate with the National Rail Data Portal (NRDP)
#'
#' Obtains a short-lived authentication token from
#' `https://opendata.nationalrail.co.uk/authenticate` using credentials stored
#' in `NRDP_USER` and `NRDP_PASS`.
#'
#' Note: NRDP accounts expire automatically if unused for more than 1 month.
#' Running scheduled downloads at least monthly prevents expiry.
#'
#' @param user NRDP account email/username. Defaults to `Sys.getenv("NRDP_USER")`.
#' @param pass NRDP password. Defaults to `Sys.getenv("NRDP_PASS")`.
#'
#' @return Character string containing the `X-Auth-Token` value.
#' @export
uk_rail_authenticate <- function(
  user = Sys.getenv("NRDP_USER"),
  pass = Sys.getenv("NRDP_PASS")
) {
  if (!nzchar(user) || !nzchar(pass)) {
    cli::cli_abort(
      "Missing National Rail Data Portal credentials. Set {.envvar NRDP_USER} and {.envvar NRDP_PASS} in {.file .Renviron}."
    )
  }

  resp <- httr2::request("https://opendata.nationalrail.co.uk/authenticate") |>
    httr2::req_body_form(username = user, password = pass) |>
    httr2::req_user_agent(uk_user_agent()) |>
    httr2::req_perform()

  body <- httr2::resp_body_json(resp)
  if (is.null(body$token)) {
    cli::cli_abort("NRDP authentication succeeded but no token was returned.")
  }
  body$token
}

#' Download Static Timetable or Fares Archive from National Rail Data Portal
#'
#' Downloads the latest CIF timetable (`"timetable"`) or fares (`"fares"`) ZIP
#' archive from the National Rail Data Portal using `X-Auth-Token`.
#'
#' @param feed Either `"timetable"` (v3.0) or `"fares"` (v2.0).
#' @param dest_dir Local directory to save the downloaded ZIP archive. Defaults to
#'   `uk_get_data_directory("rail")`.
#' @param token Optional auth token from `uk_rail_authenticate()`. If `NULL`,
#'   authenticates automatically using `NRDP_USER` and `NRDP_PASS`.
#' @param overwrite Logical; overwrite existing non-empty file? Defaults to `FALSE`.
#'
#' @return Invisibly returns the path to the downloaded ZIP file.
#' @export
uk_rail_download <- function(
  feed = c("timetable", "fares"),
  dest_dir = uk_get_data_directory("rail"),
  token = NULL,
  overwrite = FALSE
) {
  feed <- match.arg(feed)
  if (is.null(token)) {
    token <- uk_rail_authenticate()
  }

  endpoint <- switch(
    feed,
    timetable = "https://opendata.nationalrail.co.uk/api/staticfeeds/3.0/timetable",
    fares = "https://opendata.nationalrail.co.uk/api/staticfeeds/2.0/fares"
  )

  dest_path <- fs::path(dest_dir, sprintf("nrdp_%s_%s.zip", feed, Sys.Date()))
  uk_download_file(
    url = endpoint,
    dest_path = dest_path,
    overwrite = overwrite,
    headers = list("X-Auth-Token" = token),
    check_zip = TRUE
  )
}
