#' Default User-Agent for uktransit Requests
#'
#' Returns a descriptive User-Agent string (`"uktransit/0.1 (+https://github.com/itsleeds/uktransit)"`).
#' Using a descriptive package User-Agent avoids HTTP 403 rejections from hosts
#' such as Zenodo that block generic browser User-Agent strings.
#'
#' @return Character scalar User-Agent string.
#' @export
uk_user_agent <- function() {
  "uktransit/0.1 (+https://github.com/itsleeds/uktransit)"
}

is_zip_magic <- function(path) {
  if (!fs::file_exists(path) || as.numeric(fs::file_size(path)) < 4) {
    return(FALSE)
  }
  con <- file(path, "rb")
  on.exit(close(con), add = TRUE)
  sig <- readBin(con, what = "raw", n = 2L)
  length(sig) == 2L && identical(sig, charToRaw("PK"))
}

#' Download a File with Retries, Atomic Writes, and Optional ZIP Validation
#'
#' Streams a remote file to a `.part` temporary file, applies exponential
#' backoff with jitter on transient HTTP errors (`429`, `500`, `502`, `503`,
#' `504`) and network glitches, optionally validates ZIP magic bytes (`PK`),
#' and moves the completed file atomically to `dest_path`.
#'
#' @param url Remote URL to download.
#' @param dest_path Local destination file path.
#' @param overwrite Logical; if `FALSE` (default) and a non-empty file already
#'   exists at `dest_path`, skips downloading and returns `dest_path`.
#' @param max_tries Maximum number of download attempts (default `5L`).
#' @param throttle_sec Optional delay in seconds before starting the request.
#' @param timeout Request timeout in seconds (default `3600`).
#' @param headers Optional named character vector or list of extra HTTP headers.
#' @param check_zip Logical; if `TRUE`, verifies the downloaded file starts with
#'   `PK` ZIP magic bytes and aborts if an HTML wrapper/error page was saved.
#' @param quiet Logical; suppress progress messages if `TRUE`.
#'
#' @return Invisibly returns `dest_path` as a character string.
#' @export
uk_download_file <- function(
  url,
  dest_path,
  overwrite = FALSE,
  max_tries = 5L,
  throttle_sec = 0,
  timeout = 3600,
  headers = list(),
  check_zip = FALSE,
  quiet = FALSE
) {
  dest_path <- as.character(dest_path)
  fs::dir_create(fs::path_dir(dest_path), recurse = TRUE)

  if (!isTRUE(overwrite) && fs::file_exists(dest_path) && as.numeric(fs::file_size(dest_path)) > 0) {
    if (!isTRUE(quiet)) {
      cli::cli_inform("Skipping existing {.path {dest_path}}.")
    }
    return(invisible(dest_path))
  }

  if (throttle_sec > 0) {
    Sys.sleep(throttle_sec)
  }

  part_path <- paste0(dest_path, ".part")
  on.exit({
    if (fs::file_exists(part_path)) {
      try(fs::file_delete(part_path), silent = TRUE)
    }
  }, add = TRUE)

  req <- httr2::request(url) |>
    httr2::req_user_agent(uk_user_agent()) |>
    httr2::req_timeout(timeout)

  if (length(headers) > 0) {
    req <- do.call(httr2::req_headers, c(list(.req = req), as.list(headers)))
  }

  req <- httr2::req_retry(
    req,
    max_tries = as.integer(max_tries),
    is_transient = function(resp) {
      httr2::resp_status(resp) %in% c(429L, 500L, 502L, 503L, 504L)
    },
    backoff = function(i) {
      min(300, (2^i) + (sample.int(1000L, 1L) / 1000))
    }
  )

  if (!isTRUE(quiet)) {
    cli::cli_inform("Downloading {.url {url}} to {.path {dest_path}}...")
  }

  last_err <- NULL
  succeeded <- FALSE
  for (attempt in seq_len(max(1L, as.integer(max_tries)))) {
    if (fs::file_exists(part_path)) {
      fs::file_delete(part_path)
    }
    res <- tryCatch(
      {
        httr2::req_perform(req, path = part_path)
        TRUE
      },
      error = function(e) {
        last_err <<- e
        FALSE
      }
    )
    if (isTRUE(res)) {
      succeeded <- TRUE
      break
    }
    if (attempt < max_tries) {
      # Don't retry deterministic 4xx client errors other than 429
      msg <- conditionMessage(last_err)
      if (grepl("HTTP 4(0[0-9]|1[0-9]|2[0-8])", msg)) {
        break
      }
      wait_s <- min(120, (2^attempt) + (sample.int(1000L, 1L) / 1000))
      if (!isTRUE(quiet)) {
        cli::cli_warn("Attempt {attempt} failed ({msg}); retrying in {round(wait_s, 1)}s...")
      }
      Sys.sleep(wait_s)
    }
  }

  if (!isTRUE(succeeded)) {
    cli::cli_abort("Download failed for {.url {url}}: {conditionMessage(last_err)}")
  }

  if (!fs::file_exists(part_path) || as.numeric(fs::file_size(part_path)) == 0) {
    cli::cli_abort("Downloaded file is empty for {.url {url}}.")
  }

  if (isTRUE(check_zip) && !is_zip_magic(part_path)) {
    cli::cli_abort(
      "Downloaded file for {.url {url}} does not have valid ZIP magic bytes (PK); got HTML or non-ZIP payload."
    )
  }

  if (fs::file_exists(dest_path)) {
    fs::file_delete(dest_path)
  }
  fs::file_move(part_path, dest_path)

  if (!isTRUE(quiet)) {
    size_mb <- round(as.numeric(fs::file_size(dest_path)) / 1024^2, 2)
    cli::cli_inform("Saved {.path {dest_path}} ({size_mb} MB).")
  }

  invisible(dest_path)
}

#' Append a Download Event to MANIFEST.tsv
#'
#' Records downloaded or attempted dataset files in a tab-separated manifest
#' under `data_dir`.
#'
#' @param source Source identifier (e.g. `"orr"`, `"govuk"`, `"nptdr"`).
#' @param dataset Dataset/table identifier.
#' @param url Source URL.
#' @param path Local file path (or `NA_character_` on failure).
#' @param status Status string such as `"ok"`, `"skipped"`, or `"error"`.
#' @param note Optional diagnostic note.
#' @param data_dir Base data directory (defaults to `uk_get_data_directory()`).
#'
#' @return Invisibly returns the path to `MANIFEST.tsv`.
#' @export
uk_manifest_log <- function(
  source,
  dataset,
  url,
  path,
  status = "ok",
  note = "",
  data_dir = uk_get_data_directory()
) {
  fs::dir_create(data_dir, recurse = TRUE)
  manifest_path <- as.character(fs::path(data_dir, "MANIFEST.tsv"))

  if (!fs::file_exists(manifest_path)) {
    header <- paste(
      c("timestamp_utc", "source", "dataset", "status", "size_bytes", "path", "url", "note"),
      collapse = "\t"
    )
    writeLines(header, con = manifest_path)
  }

  size_bytes <- if (!is.null(path) && !is.na(path) && nzchar(path) && fs::file_exists(path)) {
    as.character(as.numeric(fs::file_size(path)))
  } else {
    "0"
  }

  clean_field <- function(x) {
    if (is.null(x) || length(x) == 0L || is.na(x)) {
      return("")
    }
    gsub("[\t\r\n]+", " ", as.character(x[1L]))
  }

  ts <- format(Sys.time(), "%Y-%m-%dT%H:%M:%SZ", tz = "UTC")
  row <- paste(
    c(
      ts,
      clean_field(source),
      clean_field(dataset),
      clean_field(status),
      size_bytes,
      clean_field(path),
      clean_field(url),
      clean_field(note)
    ),
    collapse = "\t"
  )
  cat(row, "\n", file = manifest_path, sep = "", append = TRUE)
  invisible(manifest_path)
}

#' Compute Total Disk Usage in GB Under the Data Directory
#'
#' Resolves symlinks via `fs::path_real()` and sums file sizes recursively in
#' gigabytes (base-1024, i.e., GiB).
#'
#' @param data_dir Base data directory (defaults to `uk_get_data_directory()`).
#'
#' @return Numeric scalar giving total size in GB (GiB).
#' @export
uk_disk_usage_gb <- function(data_dir = uk_get_data_directory()) {
  if (!fs::dir_exists(data_dir)) {
    return(0)
  }
  real_dir <- fs::path_real(data_dir)
  info <- fs::dir_info(real_dir, recurse = TRUE, type = "file", fail = FALSE)
  if (nrow(info) == 0L) {
    return(0)
  }
  round(sum(as.numeric(info$size), na.rm = TRUE) / (1024^3), 3)
}
