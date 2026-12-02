#' List Files on the Traveline National Dataset (TNDS) FTP Server
#'
#' Connects to `ftp://ftp.tnds.basemap.co.uk/` using credentials from
#' `TNDS_USER` and `TNDS_PASS` environment variables and lists available
#' regional TransXChange archives.
#'
#' @param path Optional subdirectory on the FTP server (e.g. `""` for root or
#'   `"TNDSV2.5/"`).
#' @param user Traveline FTP username. Defaults to `Sys.getenv("TNDS_USER")`.
#' @param pass Traveline FTP password. Defaults to `Sys.getenv("TNDS_PASS")`.
#'
#' @return Character vector of file/directory names on the FTP server.
#' @export
uk_tnds_list <- function(
  path = "",
  user = Sys.getenv("TNDS_USER"),
  pass = Sys.getenv("TNDS_PASS")
) {
  if (!nzchar(user) || !nzchar(pass)) {
    cli::cli_abort(
      "Missing TNDS FTP credentials. Set {.envvar TNDS_USER} and {.envvar TNDS_PASS} in {.file .Renviron}."
    )
  }

  url <- paste0("ftp://ftp.tnds.basemap.co.uk/", sub("^/", "", path))
  h <- curl::new_handle(dirlistonly = TRUE, userpwd = paste0(user, ":", pass))
  con <- curl::curl(url, "r", handle = h)
  on.exit(close(con), add = TRUE)
  readLines(con, warn = FALSE)
}

#' Download a Regional Archive from the TNDS FTP Server
#'
#' Downloads a named file (e.g., `"Y.zip"` for Yorkshire) from
#' `ftp://ftp.tnds.basemap.co.uk/` using `TNDS_USER` and `TNDS_PASS`.
#'
#' @param remote_file Remote path on the TNDS FTP server (e.g., `"Y.zip"`).
#' @param dest_dir Local directory to save the downloaded ZIP archive. Defaults to
#'   `uk_get_data_directory("tnds")`.
#' @param user Traveline FTP username. Defaults to `Sys.getenv("TNDS_USER")`.
#' @param pass Traveline FTP password. Defaults to `Sys.getenv("TNDS_PASS")`.
#'
#' @return Invisibly returns the path to the downloaded file.
#' @export
uk_tnds_download <- function(
  remote_file,
  dest_dir = uk_get_data_directory("tnds"),
  user = Sys.getenv("TNDS_USER"),
  pass = Sys.getenv("TNDS_PASS")
) {
  if (!nzchar(user) || !nzchar(pass)) {
    cli::cli_abort(
      "Missing TNDS FTP credentials. Set {.envvar TNDS_USER} and {.envvar TNDS_PASS} in {.file .Renviron}."
    )
  }

  fs::dir_create(dest_dir, recurse = TRUE)
  url <- paste0("ftp://ftp.tnds.basemap.co.uk/", sub("^/", "", remote_file))
  dest_path <- fs::path(dest_dir, paste0(Sys.Date(), "_", basename(remote_file)))

  h <- curl::new_handle(userpwd = paste0(user, ":", pass))
  cli::cli_inform("Downloading TNDS {.val {remote_file}} to {.path {dest_path}}...")
  curl::curl_download(url, destfile = dest_path, handle = h)
  invisible(as.character(dest_path))
}
