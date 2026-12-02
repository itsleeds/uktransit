encode_s3_key <- function(key) {
  segs <- strsplit(key, "/", fixed = TRUE)[[1L]]
  paste(vapply(segs, curl::curl_escape, character(1)), collapse = "/")
}

parse_tfl_s3_xml <- function(xml_text, bucket) {
  doc <- xml2::read_xml(xml_text)
  ns <- xml2::xml_ns(doc)
  if (length(ns) > 0L) {
    ns <- c(s3 = unname(ns[1L]))
    contents <- xml2::xml_find_all(doc, ".//s3:Contents", ns)
    trunc_node <- xml2::xml_find_first(doc, ".//s3:IsTruncated", ns)
    token_node <- xml2::xml_find_first(doc, ".//s3:NextContinuationToken", ns)
    get_text <- function(node, tag) {
      xml2::xml_text(xml2::xml_find_first(node, paste0("./s3:", tag), ns))
    }
  } else {
    contents <- xml2::xml_find_all(doc, ".//Contents")
    trunc_node <- xml2::xml_find_first(doc, ".//IsTruncated")
    token_node <- xml2::xml_find_first(doc, ".//NextContinuationToken")
    get_text <- function(node, tag) {
      xml2::xml_text(xml2::xml_find_first(node, paste0("./", tag)))
    }
  }

  is_truncated <- identical(tolower(xml2::xml_text(trunc_node)), "true")
  next_token <- xml2::xml_text(token_node)
  if (is.na(next_token) || !nzchar(next_token)) next_token <- NULL

  if (length(contents) == 0L) {
    df <- data.frame(
      key = character(),
      size = numeric(),
      last_modified = character(),
      url = character(),
      stringsAsFactors = FALSE
    )
    return(list(items = df, is_truncated = is_truncated, next_token = next_token))
  }

  keys <- vapply(contents, get_text, character(1), tag = "Key")
  sizes <- as.numeric(vapply(contents, get_text, character(1), tag = "Size"))
  lms <- vapply(contents, get_text, character(1), tag = "LastModified")
  keep <- !endsWith(keys, "/") & sizes > 0
  keys <- keys[keep]
  sizes <- sizes[keep]
  lms <- lms[keep]

  base_host <- if (identical(bucket, "timetables")) {
    "https://s3-eu-west-1.amazonaws.com/timetables.data.tfl.gov.uk"
  } else {
    sprintf("https://%s.data.tfl.gov.uk", bucket)
  }
  urls <- sprintf(
    "%s/%s",
    base_host,
    vapply(keys, encode_s3_key, character(1))
  )

  df <- data.frame(
    key = keys,
    size = sizes,
    last_modified = lms,
    url = urls,
    stringsAsFactors = FALSE
  )
  list(items = df, is_truncated = is_truncated, next_token = next_token)
}

#' List Objects in a Public TfL Open Data S3 Bucket
#'
#' Queries the S3 ListObjectsV2 XML API on `s3-eu-west-1.amazonaws.com` for one
#' of TfL's public data buckets (`"crowding"`, `"cycling"`, `"roads"`,
#' `"timetables"`). Properly URL-encodes keys (including filenames with trailing
#' spaces such as `Journeys_2025_2026 .csv`).
#'
#' @param bucket One of `"crowding"`, `"cycling"`, `"roads"`, or `"timetables"`.
#' @param prefix Optional S3 key prefix (e.g. `"NUMBAT/"`, `"Network Demand/"`).
#'
#' @return A `data.frame` with columns `key`, `size`, `last_modified`, and `url`.
#' @export
uk_tfl_s3_list <- function(
  bucket = c("crowding", "cycling", "roads", "timetables"),
  prefix = ""
) {
  bucket <- match.arg(bucket)
  endpoint <- sprintf("https://s3-eu-west-1.amazonaws.com/%s.data.tfl.gov.uk/", bucket)

  all_items <- list()
  token <- NULL
  repeat {
    req <- httr2::request(endpoint) |>
      httr2::req_url_query(`list-type` = "2", prefix = prefix) |>
      httr2::req_user_agent(uk_user_agent()) |>
      httr2::req_retry(max_tries = 4L)

    if (!is.null(token)) {
      req <- httr2::req_url_query(req, `continuation-token` = token)
    }

    resp <- httr2::req_perform(req)
    parsed <- parse_tfl_s3_xml(httr2::resp_body_string(resp), bucket = bucket)
    all_items[[length(all_items) + 1L]] <- parsed$items

    if (!isTRUE(parsed$is_truncated) || is.null(parsed$next_token)) {
      break
    }
    token <- parsed$next_token
  }

  do.call(rbind, all_items)
}

#' Download Files from a Public TfL S3 Bucket
#'
#' Lists objects via `uk_tfl_s3_list()` and downloads matching files into
#' `dest_dir`, preserving S3 key subdirectories.
#'
#' @param bucket One of `"crowding"`, `"cycling"`, `"roads"`, or `"timetables"`.
#' @param prefix Optional S3 key prefix (e.g. `"NUMBAT/"`).
#' @param pattern Optional regular expression matched against `key`.
#' @param dest_dir Local destination directory. Defaults to
#'   `uk_get_data_directory(fs::path("tfl", bucket))`.
#' @param overwrite Logical; overwrite existing non-empty files? Defaults to `FALSE`.
#' @param throttle_sec Delay in seconds between downloads (default `0.1`).
#'
#' @return Invisibly returns a character vector of downloaded file paths.
#' @export
uk_tfl_s3_download <- function(
  bucket = c("crowding", "cycling", "roads", "timetables"),
  prefix = "",
  pattern = NULL,
  dest_dir = uk_get_data_directory(fs::path("tfl", bucket)),
  overwrite = FALSE,
  throttle_sec = 0.1
) {
  bucket <- match.arg(bucket)
  items <- uk_tfl_s3_list(bucket = bucket, prefix = prefix)
  if (!is.null(pattern) && nrow(items) > 0L) {
    items <- items[grepl(pattern, items$key, ignore.case = TRUE), , drop = FALSE]
  }
  if (nrow(items) == 0L) {
    cli::cli_warn("No S3 objects matched in TfL bucket {.val {bucket}}.")
    return(invisible(character()))
  }

  out <- character()
  for (i in seq_len(nrow(items))) {
    dest_path <- fs::path(dest_dir, items$key[i])
    is_zip <- grepl("\\.zip$", items$key[i], ignore.case = TRUE)
    uk_download_file(
      url = items$url[i],
      dest_path = dest_path,
      overwrite = overwrite,
      throttle_sec = if (i > 1L) throttle_sec else 0,
      check_zip = is_zip
    )
    out <- c(out, as.character(dest_path))
  }
  invisible(out)
}

#' List Resources in a London Datastore Package
#'
#' Queries `https://data.london.gov.uk/api/action/package_show?id=<id>` and
#' returns a `data.frame` of available resource files.
#'
#' @param id Package slug or 5-character Datastore ID (e.g. `"ep8ow"`, `"em8qy"`).
#'
#' @return A `data.frame` with columns `resource_id`, `title`, `format`, `url`,
#'   and `file_size`.
#' @export
uk_london_datastore_resources <- function(id) {
  resp <- httr2::request("https://data.london.gov.uk/api/action/package_show") |>
    httr2::req_url_query(id = id) |>
    httr2::req_user_agent(uk_user_agent()) |>
    httr2::req_retry(max_tries = 4L) |>
    httr2::req_perform()

  parsed <- httr2::resp_body_json(resp)
  pkg <- parsed$result %||% parsed
  res <- pkg$resources

  if (is.null(res) || length(res) == 0L) {
    return(data.frame(
      resource_id = character(),
      title = character(),
      format = character(),
      url = character(),
      file_size = numeric(),
      stringsAsFactors = FALSE
    ))
  }

  # Handle named list (UUID -> resource object) or unnamed list
  res_ids <- names(res)
  rows <- lapply(seq_along(res), function(i) {
    r <- res[[i]]
    rid <- r$id %||% if (!is.null(res_ids) && nzchar(res_ids[i])) res_ids[i] else as.character(i)
    data.frame(
      resource_id = as.character(rid),
      title = as.character(r$title %||% r$name %||% rid),
      format = as.character(r$format %||% NA_character_),
      url = as.character(r$url %||% NA_character_),
      file_size = as.numeric(r$file_size %||% r$size %||% NA_real_),
      stringsAsFactors = FALSE
    )
  })
  df <- do.call(rbind, rows)
  df[!is.na(df$url) & nzchar(df$url), , drop = FALSE]
}

#' Download Resources from a London Datastore Package
#'
#' Resolves resource URLs via `uk_london_datastore_resources()` and downloads
#' matching files into `dest_dir`.
#'
#' @param id Package slug or 5-character ID (e.g. `"ep8ow"`).
#' @param pattern Optional regular expression matched against resource URL or title.
#' @param dest_dir Local directory to save files. Defaults to
#'   `uk_get_data_directory(fs::path("tfl/london_datastore", id))`.
#' @param overwrite Logical; overwrite existing non-empty files? Defaults to `FALSE`.
#' @param throttle_sec Delay in seconds between downloads (default `0.2`).
#'
#' @return Invisibly returns a character vector of downloaded file paths.
#' @export
uk_london_datastore_download <- function(
  id,
  pattern = NULL,
  dest_dir = uk_get_data_directory(fs::path("tfl/london_datastore", id)),
  overwrite = FALSE,
  throttle_sec = 0.2
) {
  res <- uk_london_datastore_resources(id)
  if (!is.null(pattern) && nrow(res) > 0L) {
    hit <- grepl(pattern, res$url, ignore.case = TRUE) |
      grepl(pattern, res$title, ignore.case = TRUE)
    res <- res[hit, , drop = FALSE]
  }
  if (nrow(res) == 0L) {
    cli::cli_warn("No matching London Datastore resources found for {.val {id}}.")
    return(invisible(character()))
  }

  fs::dir_create(dest_dir, recurse = TRUE)
  out <- character()
  for (i in seq_len(nrow(res))) {
    raw_name <- utils_url_basename(res$url[i])
    fname <- utils::URLdecode(raw_name)
    if (!nzchar(fname)) fname <- paste0(res$resource_id[i], ".", tolower(res$format[i] %||% "dat"))
    dest_path <- fs::path(dest_dir, fname)
    is_zip <- grepl("\\.zip$", fname, ignore.case = TRUE)
    uk_download_file(
      url = res$url[i],
      dest_path = dest_path,
      overwrite = overwrite,
      throttle_sec = if (i > 1L) throttle_sec else 0,
      check_zip = is_zip
    )
    out <- c(out, as.character(dest_path))
  }
  invisible(out)
}

utils_url_basename <- function(u) {
  basename(sub("\\?.*$", "", u))
}

#' Download TfL Syndication Timetable and Bus Stop Feeds
#'
#' Downloads TfL's unauthenticated Journey Planner TransXChange timetables ZIP
#' and bus stop / sequence CSVs from `tfl.gov.uk/tfl/syndication/feeds/`.
#'
#' @param feeds Character vector of feeds to download: any subset of
#'   `c("timetables", "bus_stops", "bus_sequences")`.
#' @param dest_dir Local directory to save files. Defaults to
#'   `uk_get_data_directory("tfl/syndication")`.
#' @param overwrite Logical; overwrite existing non-empty files? Defaults to `FALSE`.
#'
#' @return Invisibly returns a named character vector of downloaded file paths.
#' @export
uk_tfl_syndication_download <- function(
  feeds = c("timetables", "bus_stops", "bus_sequences"),
  dest_dir = uk_get_data_directory("tfl/syndication"),
  overwrite = FALSE
) {
  feeds <- match.arg(feeds, several.ok = TRUE)
  feed_urls <- c(
    timetables = "https://tfl.gov.uk/tfl/syndication/feeds/journey-planner-timetables.zip",
    bus_stops = "https://tfl.gov.uk/tfl/syndication/feeds/bus-stops.csv",
    bus_sequences = "https://tfl.gov.uk/tfl/syndication/feeds/bus-sequences.csv"
  )

  out <- character()
  for (f in feeds) {
    u <- unname(feed_urls[f])
    fname <- paste0(Sys.Date(), "_", basename(u))
    dest_path <- fs::path(dest_dir, fname)
    uk_download_file(
      url = u,
      dest_path = dest_path,
      overwrite = overwrite,
      check_zip = identical(f, "timetables")
    )
    out[f] <- as.character(dest_path)
  }
  invisible(out)
}
