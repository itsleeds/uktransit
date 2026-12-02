#' Download NaPTAN Stop Locations
#'
#' Downloads National Public Transport Access Nodes (NaPTAN) stop locations from
#' the DfT NaPTAN v1 API (`https://naptan.api.dft.gov.uk/v1/access-nodes`).
#' No authentication is required. Note that `naptan.api.dft.gov.uk` rejects
#' HTTP `HEAD` requests (HTTP 405), so downloads stream directly via `GET`.
#'
#' @param dest_dir Directory where the downloaded file will be saved. Defaults to
#'   `uk_get_data_directory("naptan")`.
#' @param atco_area_codes Optional character vector of 3-digit ATCO area codes
#'   (e.g., `"450"` for West Yorkshire). If `NULL` (default), downloads the full
#'   Great Britain dataset (~102 MB CSV).
#' @param format Output format: `"csv"` (default) or `"xml"`.
#' @param filename Optional output filename. Defaults to a date-stamped name
#'   such as `"naptan_all_2026-12-01.csv"` or `"naptan_450_2026-12-01.csv"`.
#' @param overwrite Logical; overwrite existing non-empty file? Defaults to `FALSE`.
#'
#' @return Invisibly returns the path to the downloaded file.
#' @export
uk_naptan_download <- function(
  dest_dir = uk_get_data_directory("naptan"),
  atco_area_codes = NULL,
  format = c("csv", "xml"),
  filename = NULL,
  overwrite = FALSE
) {
  format <- match.arg(format)

  url <- sprintf("https://naptan.api.dft.gov.uk/v1/access-nodes?dataFormat=%s", format)
  if (!is.null(atco_area_codes)) {
    codes <- paste(as.character(atco_area_codes), collapse = ",")
    url <- paste0(url, "&atcoAreaCodes=", curl::curl_escape(codes))
  }

  if (is.null(filename)) {
    tag <- if (is.null(atco_area_codes)) "all" else paste(atco_area_codes, collapse = "-")
    filename <- sprintf("naptan_%s_%s.%s", tag, Sys.Date(), format)
  }

  dest_path <- fs::path(dest_dir, filename)
  uk_download_file(url = url, dest_path = dest_path, overwrite = overwrite)
}

#' Download National Public Transport Gazetteer (NPTG)
#'
#' Downloads the DfT National Public Transport Gazetteer (NPTG) either as the
#' complete XML archive (`"xml"`, ~55 MB) or the localities table (`"csv"`, ~5 MB).
#' No authentication is required. Note that `naptan.api.dft.gov.uk` rejects
#' HTTP `HEAD` requests (HTTP 405).
#'
#' @param format Output format: `"xml"` (default) or `"csv"`.
#' @param dest_dir Directory where the downloaded file will be saved. Defaults to
#'   `uk_get_data_directory("nptg")`.
#' @param filename Optional output filename. Defaults to
#'   `"nptg_<YYYY-MM-DD>.xml"` or `"nptg_localities_<YYYY-MM-DD>.csv"`.
#' @param overwrite Logical; overwrite existing non-empty file? Defaults to `FALSE`.
#'
#' @return Invisibly returns the path to the downloaded file.
#' @export
uk_nptg_download <- function(
  format = c("xml", "csv"),
  dest_dir = uk_get_data_directory("nptg"),
  filename = NULL,
  overwrite = FALSE
) {
  format <- match.arg(format)
  url <- switch(
    format,
    xml = "https://naptan.api.dft.gov.uk/v1/nptg",
    csv = "https://naptan.api.dft.gov.uk/v1/nptg/localities"
  )
  if (is.null(filename)) {
    filename <- switch(
      format,
      xml = sprintf("nptg_%s.xml", Sys.Date()),
      csv = sprintf("nptg_localities_%s.csv", Sys.Date())
    )
  }
  dest_path <- fs::path(dest_dir, filename)
  uk_download_file(url = url, dest_path = dest_path, overwrite = overwrite)
}
