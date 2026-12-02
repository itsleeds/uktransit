#' Download NPTDR Historical National Timetable Archives (2004–2011)
#'
#' Downloads annual October snapshots of the National Public Transport Data
#' Repository (NPTDR, 2004–2011) from the UK Government Web Archive using the
#' raw `id_` replay modifier so binary ZIP archives are returned unmodified.
#'
#' @param years Integer vector of years in `2004:2011` (defaults to all 8 years).
#' @param dest_dir Local directory to save files. Defaults to
#'   `uk_get_data_directory("nptdr")`.
#' @param overwrite Logical; overwrite existing non-empty files? Defaults to `FALSE`.
#' @param throttle_sec Delay in seconds between downloads (default `1`).
#'
#' @return Invisibly returns a named character vector of downloaded ZIP paths.
#' @export
uk_nptdr_download <- function(
  years = 2004:2011,
  dest_dir = uk_get_data_directory("nptdr"),
  overwrite = FALSE,
  throttle_sec = 1
) {
  years <- as.integer(years)
  bad <- setdiff(years, 2004:2011)
  if (length(bad) > 0L) {
    cli::cli_abort("NPTDR years must be within 2004:2011 (invalid: {.val {bad}}).")
  }

  out <- character()
  for (i in seq_along(years)) {
    yr <- years[i]
    url <- sprintf(
      "https://webarchive.nationalarchives.gov.uk/ukgwa/20200811183150id_/http://data.dft.gov.uk.s3.amazonaws.com/nptdr/October-%d.zip",
      yr
    )
    dest_path <- fs::path(dest_dir, sprintf("nptdr_October-%d.zip", yr))
    uk_download_file(
      url = url,
      dest_path = dest_path,
      overwrite = overwrite,
      throttle_sec = if (i > 1L) throttle_sec else 0,
      check_zip = TRUE
    )
    out[as.character(yr)] <- as.character(dest_path)
  }
  invisible(out)
}

parse_ukgwa_timemap <- function(text) {
  lines <- unlist(strsplit(text, ",\\s*(?=<)", perl = TRUE))
  lines <- trimws(lines)
  memento_lines <- lines[grepl('rel="[^"]*memento[^"]*"', lines)]
  if (length(memento_lines) == 0L) {
    return(data.frame(
      timestamp = character(),
      datetime = character(),
      memento_url = character(),
      raw_url = character(),
      stringsAsFactors = FALSE
    ))
  }

  urls <- sub("^<([^>]+)>.*$", "\\1", memento_lines)
  dts <- ifelse(
    grepl('datetime="[^"]+"', memento_lines),
    sub('^.*datetime="([^"]+)".*$', "\\1", memento_lines),
    NA_character_
  )
  ts <- ifelse(
    grepl("/ukgwa/([0-9]{14})", urls),
    sub("^.*/ukgwa/([0-9]{14}).*$", "\\1", urls),
    NA_character_
  )
  raw_urls <- sub("(/ukgwa/[0-9]{14})/", "\\1id_/", urls)

  data.frame(
    timestamp = ts,
    datetime = dts,
    memento_url = urls,
    raw_url = raw_urls,
    stringsAsFactors = FALSE
  )
}

#' List UK Government Web Archive (UKGWA) Mementos for a URL
#'
#' Queries the Memento Link timemap on `webarchive.nationalarchives.gov.uk` and
#' constructs raw `id_` download URLs for each archived snapshot.
#'
#' @param url Original target URL (e.g.
#'   `"http://naptan.app.dft.gov.uk/DataRequest/Naptan.ashx"`).
#'
#' @return A `data.frame` with columns `timestamp`, `datetime`, `memento_url`,
#'   and `raw_url`.
#' @export
uk_ukgwa_mementos <- function(url) {
  tm_url <- paste0("https://webarchive.nationalarchives.gov.uk/ukgwa/timemap/link/", url)
  resp <- httr2::request(tm_url) |>
    httr2::req_user_agent(uk_user_agent()) |>
    httr2::req_retry(max_tries = 4L) |>
    httr2::req_perform()

  parse_ukgwa_timemap(httr2::resp_body_string(resp))
}

#' List Files Attached to a Zenodo Record
#'
#' Queries `https://zenodo.org/api/records/<record_id>` using `uk_user_agent()`
#' and returns file metadata including sizes, MD5 checksums, and direct content
#' download URLs.
#'
#' @param record_id Numeric or character Zenodo record ID (e.g. `"14779119"`).
#'
#' @return A `data.frame` with columns `key`, `size`, `checksum`, and `url`.
#' @export
uk_zenodo_files <- function(record_id) {
  api_url <- sprintf("https://zenodo.org/api/records/%s", as.character(record_id))
  resp <- httr2::request(api_url) |>
    httr2::req_user_agent(uk_user_agent()) |>
    httr2::req_retry(max_tries = 4L) |>
    httr2::req_perform()

  parsed <- httr2::resp_body_json(resp)
  files <- parsed$files
  if (is.null(files) || length(files) == 0L) {
    return(data.frame(
      key = character(),
      size = numeric(),
      checksum = character(),
      url = character(),
      stringsAsFactors = FALSE
    ))
  }

  rows <- lapply(files, function(f) {
    u <- f$links$self %||% sprintf(
      "https://zenodo.org/api/records/%s/files/%s/content",
      as.character(record_id),
      curl::curl_escape(f$key)
    )
    # Zenodo API self links end in /content or are .../files/<key>/content
    if (!endsWith(u, "/content")) {
      u <- paste0(sub("/$", "", u), "/content")
    }
    data.frame(
      key = as.character(f$key %||% NA_character_),
      size = as.numeric(f$size %||% NA_real_),
      checksum = as.character(f$checksum %||% NA_character_),
      url = u,
      stringsAsFactors = FALSE
    )
  })
  do.call(rbind, rows)
}

#' Download Files from a Zenodo Record
#'
#' Resolves files via `uk_zenodo_files()`, downloads them to `dest_dir`, and
#' verifies MD5 checksums when provided by Zenodo.
#'
#' @param record_id Numeric or character Zenodo record ID.
#' @param files Optional character vector of file `key` names (or regex when a
#'   single string not matching exact keys). If `NULL`, downloads all files.
#' @param dest_dir Local directory to save files. Defaults to
#'   `uk_get_data_directory(fs::path("zenodo", as.character(record_id)))`.
#' @param overwrite Logical; overwrite existing non-empty files? Defaults to `FALSE`.
#' @param verify_md5 Logical; verify MD5 checksum when `md5:...` metadata is
#'   available? Defaults to `TRUE`.
#' @param throttle_sec Delay in seconds between downloads (default `0.5`).
#'
#' @return Invisibly returns a character vector of downloaded file paths.
#' @export
uk_zenodo_download <- function(
  record_id,
  files = NULL,
  dest_dir = uk_get_data_directory(fs::path("zenodo", as.character(record_id))),
  overwrite = FALSE,
  verify_md5 = TRUE,
  throttle_sec = 0.5
) {
  tbl <- uk_zenodo_files(record_id)
  if (!is.null(files) && nrow(tbl) > 0L) {
    exact <- tbl$key %in% files
    if (any(exact)) {
      tbl <- tbl[exact, , drop = FALSE]
    } else if (length(files) == 1L) {
      tbl <- tbl[grepl(files, tbl$key, ignore.case = TRUE), , drop = FALSE]
    } else {
      tbl <- tbl[0L, , drop = FALSE]
    }
  }
  if (nrow(tbl) == 0L) {
    cli::cli_warn("No matching files found for Zenodo record {.val {record_id}}.")
    return(invisible(character()))
  }

  fs::dir_create(dest_dir, recurse = TRUE)
  out <- character()
  for (i in seq_len(nrow(tbl))) {
    dest_path <- fs::path(dest_dir, tbl$key[i])
    is_zip <- grepl("\\.zip$", tbl$key[i], ignore.case = TRUE)
    uk_download_file(
      url = tbl$url[i],
      dest_path = dest_path,
      overwrite = overwrite,
      throttle_sec = if (i > 1L) throttle_sec else 0,
      timeout = 14400,
      check_zip = is_zip
    )
    cs <- tbl$checksum[i]
    if (isTRUE(verify_md5) && !is.na(cs) && startsWith(cs, "md5:")) {
      expected <- sub("^md5:", "", cs)
      actual <- unname(tools::md5sum(as.character(dest_path)))
      if (!identical(tolower(actual), tolower(expected))) {
        cli::cli_abort(
          "MD5 mismatch for {.path {dest_path}}: expected {.val {expected}}, got {.val {actual}}."
        )
      }
    }
    out <- c(out, as.character(dest_path))
  }
  invisible(out)
}

#' Download Daily BODS Archives from Open Innovations Data Library
#'
#' Downloads archived daily BODS timetable (`"timetables"`) or ~30s bundled
#' GTFS-RT (`"gtfsrt"`) ZIPs from `https://data.datalibrary.uk/transport/BODS-ARCHIVE/`.
#' Enforces polite throttling (`>= 2s` by default) and skips missing `404` dates
#' with a warning.
#'
#' @param feed Either `"timetables"` or `"gtfsrt"`.
#' @param dates Vector of `Date` objects or `"YYYY-MM-DD"` strings.
#' @param dest_dir Local directory to save files. Defaults to
#'   `uk_get_data_directory(fs::path("datalibrary_bods", feed))`.
#' @param overwrite Logical; overwrite existing non-empty files? Defaults to `FALSE`.
#' @param throttle_sec Minimum delay in seconds between requests (default `3`).
#'
#' @return Invisibly returns a character vector of downloaded file paths.
#' @export
uk_datalibrary_bods_download <- function(
  feed = c("timetables", "gtfsrt"),
  dates,
  dest_dir = NULL,
  overwrite = FALSE,
  throttle_sec = 3
) {
  feed <- match.arg(feed)
  if (is.null(dest_dir)) {
    dest_dir <- uk_get_data_directory(fs::path("datalibrary_bods", feed))
  }
  throttle_sec <- max(2, as.numeric(throttle_sec))
  dates <- as.Date(dates)

  fs::dir_create(dest_dir, recurse = TRUE)
  out <- character()
  for (i in seq_along(dates)) {
    d <- dates[i]
    yyyy <- format(d, "%Y")
    mm <- format(d, "%m")
    dd <- format(d, "%d")
    ymd <- format(d, "%Y%m%d")
    url <- sprintf(
      "https://data.datalibrary.uk/transport/BODS-ARCHIVE/%s/%s/%s/%s/%s-%s.zip",
      feed, yyyy, mm, dd, feed, ymd
    )
    dest_path <- fs::path(dest_dir, sprintf("%s-%s.zip", feed, ymd))

    ok <- tryCatch(
      {
        uk_download_file(
          url = url,
          dest_path = dest_path,
          overwrite = overwrite,
          throttle_sec = if (i > 1L) throttle_sec else 0,
          check_zip = TRUE
        )
        TRUE
      },
      error = function(e) {
        msg <- conditionMessage(e)
        if (grepl("HTTP 404", msg)) {
          cli::cli_warn("No archive file on data.datalibrary.uk for {feed} on {d} (404).")
          FALSE
        } else {
          cli::cli_warn("Error downloading {feed} for {d}: {msg}")
          FALSE
        }
      }
    )
    if (isTRUE(ok)) {
      out <- c(out, as.character(dest_path))
    }
  }
  invisible(out)
}
