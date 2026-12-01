#' Download NaPTAN Stop Locations
#'
#' Downloads National Public Transport Access Nodes (NaPTAN) stop locations from
#' the DfT NaPTAN v1 API (`https://naptan.api.dft.gov.uk/v1/access-nodes`).
#' No authentication is required.
#'
#' @param dest_dir Directory where the downloaded file will be saved.
#' @param atco_area_codes Optional character vector of 3-digit ATCO area codes
#'   (e.g., `"450"` for West Yorkshire). If `NULL` (default), downloads the full
#'   Great Britain dataset (~97 MB CSV).
#' @param format Output format: `"csv"` (default) or `"xml"`.
#' @param filename Optional output filename. Defaults to a date-stamped name
#'   such as `"naptan_2026-12-01.csv"` or `"naptan_450_2026-12-01.csv"`.
#'
#' @return Invisibly returns the path to the downloaded file.
#' @export
uk_naptan_download <- function(
  dest_dir = tempdir(),
  atco_area_codes = NULL,
  format = c("csv", "xml"),
  filename = NULL
) {
  format <- match.arg(format)
  fs::dir_create(dest_dir)

  req <- httr2::request("https://naptan.api.dft.gov.uk/v1/access-nodes") |>
    httr2::req_url_query(dataFormat = format) |>
    httr2::req_user_agent("uktransit (https://github.com/itsleeds/uktransit)")

  if (!is.null(atco_area_codes)) {
    codes <- paste(as.character(atco_area_codes), collapse = ",")
    req <- httr2::req_url_query(req, atcoAreaCodes = codes)
  }

  if (is.null(filename)) {
    tag <- if (is.null(atco_area_codes)) "all" else paste(atco_area_codes, collapse = "-")
    filename <- sprintf("naptan_%s_%s.%s", tag, Sys.Date(), format)
  }

  dest_path <- fs::path(dest_dir, filename)
  cli::cli_inform("Downloading NaPTAN ({format}) to {.path {dest_path}}...")

  httr2::req_perform(req, path = dest_path)

  size_mb <- round(as.numeric(fs::file_size(dest_path)) / 1024^2, 2)
  cli::cli_inform("Saved {.path {dest_path}} ({size_mb} MB).")
  invisible(dest_path)
}
