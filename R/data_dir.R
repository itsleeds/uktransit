#' Get the uktransit Data Download Directory
#'
#' Returns the directory where downloaded datasets are stored. Follows the
#' `stats19` convention by checking the `UKTRANSIT_DATA_DIRECTORY` environment
#' variable and falling back to `tempdir()` when unset.
#'
#' @param subdir Optional subdirectory name(s) appended to the base data
#'   directory (e.g. `"naptan"`, `"orr/tables"`).
#'
#' @return Character string path to the data directory (or subdirectory).
#' @export
#' @examples
#' uk_get_data_directory()
#' uk_get_data_directory("naptan")
uk_get_data_directory <- function(subdir = NULL) {
  d <- Sys.getenv("UKTRANSIT_DATA_DIRECTORY", unset = "")
  base_dir <- if (nzchar(d)) d else tempdir()
  if (is.null(subdir) || !nzchar(subdir)) {
    return(as.character(fs::path_norm(base_dir)))
  }
  as.character(fs::path(base_dir, subdir))
}

#' Set the uktransit Data Download Directory
#'
#' Sets the `UKTRANSIT_DATA_DIRECTORY` environment variable for the current R
#' session. To persist across sessions, add
#' `UKTRANSIT_DATA_DIRECTORY=/path/to/dir` to `~/.Renviron`.
#'
#' @param data_path Path to the directory where downloaded files should be
#'   stored.
#' @param create Logical; if `TRUE`, creates `data_path` recursively when it
#'   does not exist. Defaults to `FALSE`.
#'
#' @return Invisibly returns the normalised `data_path`.
#' @export
#' @examples
#' uk_set_data_directory(tempdir())
uk_set_data_directory <- function(data_path, create = FALSE) {
  if (!fs::dir_exists(data_path)) {
    if (isTRUE(create)) {
      fs::dir_create(data_path, recurse = TRUE)
    } else {
      cli::cli_abort(
        "Directory {.path {data_path}} does not exist. Create it first or pass {.arg create = TRUE}."
      )
    }
  }
  norm_path <- as.character(fs::path_norm(data_path))
  Sys.setenv(UKTRANSIT_DATA_DIRECTORY = norm_path)
  cli::cli_inform("{.envvar UKTRANSIT_DATA_DIRECTORY} set to {.path {norm_path}}.")
  invisible(norm_path)
}

#' Get the uktransit Parquet / Silver Directory
#'
#' Returns the directory where converted Parquet files and integrated Silver
#' databases are stored. Checks `UKTRANSIT_PARQUET_DIRECTORY` and falls back
#' to `fs::path(uk_get_data_directory(), "parquet")` when unset.
#'
#' @param subdir Optional subdirectory name(s) appended to the base Parquet
#'   directory (e.g. `"gtfs_parquet"`, `"publication"`).
#'
#' @return Character string path to the Parquet directory (or subdirectory).
#' @export
uk_get_parquet_directory <- function(subdir = NULL) {
  d <- Sys.getenv("UKTRANSIT_PARQUET_DIRECTORY", unset = "")
  base_dir <- if (nzchar(d)) d else as.character(fs::path(uk_get_data_directory(), "parquet"))
  if (is.null(subdir) || !nzchar(subdir)) {
    return(as.character(fs::path_norm(base_dir)))
  }
  as.character(fs::path(base_dir, subdir))
}

#' Set the uktransit Parquet / Silver Directory
#'
#' Sets the `UKTRANSIT_PARQUET_DIRECTORY` environment variable for the current R
#' session. To persist across sessions, add
#' `UKTRANSIT_PARQUET_DIRECTORY=/path/to/dir` to `~/.Renviron`.
#'
#' @param parquet_path Path to the directory for Parquet / Silver outputs.
#' @param create Logical; if `TRUE` (default), creates `parquet_path`
#'   recursively if it does not exist.
#'
#' @return Invisibly returns the normalised `parquet_path`.
#' @export
uk_set_parquet_directory <- function(parquet_path, create = TRUE) {
  if (!fs::dir_exists(parquet_path)) {
    if (isTRUE(create)) {
      fs::dir_create(parquet_path, recurse = TRUE)
    } else {
      cli::cli_abort(
        "Directory {.path {parquet_path}} does not exist. Create it first or pass {.arg create = TRUE}."
      )
    }
  }
  norm_path <- as.character(fs::path_norm(parquet_path))
  Sys.setenv(UKTRANSIT_PARQUET_DIRECTORY = norm_path)
  cli::cli_inform("{.envvar UKTRANSIT_PARQUET_DIRECTORY} set to {.path {norm_path}}.")
  invisible(norm_path)
}
