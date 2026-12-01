#' Download National Operator Codes (NOC) Database
#'
#' Downloads the complete Traveline National Operator Codes (NOC) XML dataset
#' from `https://www.travelinedata.org.uk/noc/api/1.0/nocrecords.xml`.
#' No authentication is required.
#'
#' @param dest_dir Directory where the downloaded XML file will be saved.
#' @param filename Optional output filename. Defaults to `"noc_<YYYY-MM-DD>.xml"`.
#'
#' @return Invisibly returns the path to the downloaded XML file.
#' @export
uk_noc_download <- function(
  dest_dir = tempdir(),
  filename = sprintf("noc_%s.xml", Sys.Date())
) {
  fs::dir_create(dest_dir)
  dest_path <- fs::path(dest_dir, filename)

  req <- httr2::request("https://www.travelinedata.org.uk/noc/api/1.0/nocrecords.xml") |>
    httr2::req_user_agent("uktransit (https://github.com/itsleeds/uktransit)")

  cli::cli_inform("Downloading NOC XML to {.path {dest_path}}...")
  httr2::req_perform(req, path = dest_path)

  size_mb <- round(as.numeric(fs::file_size(dest_path)) / 1024^2, 2)
  cli::cli_inform("Saved {.path {dest_path}} ({size_mb} MB).")
  invisible(dest_path)
}

#' Inspect NOC XML Metadata and Table Counts
#'
#' Reads a downloaded NOC XML file and returns the generation timestamp and
#' record counts for each top-level table.
#'
#' @param path Path to a downloaded `nocrecords.xml` file.
#'
#' @return A list with `generation_date` and a data.frame `tables` of table
#'   names and record counts.
#' @export
uk_noc_summary <- function(path) {
  doc <- xml2::read_xml(path)
  gen_date <- xml2::xml_attr(doc, "generationDate")
  children <- xml2::xml_children(doc)
  tables <- data.frame(
    table = xml2::xml_name(children),
    records = vapply(children, function(x) length(xml2::xml_children(x)), integer(1)),
    stringsAsFactors = FALSE
  )
  list(generation_date = gen_date, tables = tables)
}
