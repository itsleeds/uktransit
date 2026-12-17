#' Search OpenDataNI CKAN Packages (Experimental)
#'
#' Queries the OpenDataNI CKAN API without authentication and returns a
#' `data.frame` of matching dataset packages and resources. This Northern
#' Ireland (Translink / OpenDataNI) data source is optional and experimental.
#'
#' @param query CKAN search query string (default `"translink"`).
#' @param rows Maximum number of packages to return (default `100L`).
#' @param format_filter Optional character vector of formats to filter by
#'   (case-insensitive, e.g. `"ZIP"`, `"CSV"`, `"GeoJSON"`).
#'
#' @return A `data.frame` with columns `dataset_slug`, `dataset_title`,
#'   `metadata_modified`, `resource_name`, `format`, `last_modified`, and `url`.
#' @export
uk_ni_search_packages <- function(query = "translink", rows = 100L, format_filter = NULL) {
  req <- httr2::request(
    "https://admin.opendatani.gov.uk/api/3/action/package_search"
  ) |>
    httr2::req_url_query(q = query, rows = as.integer(rows)) |>
    httr2::req_user_agent(uk_user_agent())

  resp <- httr2::req_perform(req)
  parsed <- httr2::resp_body_json(resp)

  if (!isTRUE(parsed$success)) {
    cli::cli_abort("OpenDataNI CKAN API returned success = FALSE.")
  }

  rows_list <- list()
  for (ds in parsed$result$results) {
    for (r in ds$resources) {
      rows_list[[length(rows_list) + 1L]] <- data.frame(
        dataset_slug = ds$name %||% NA_character_,
        dataset_title = ds$title %||% NA_character_,
        metadata_modified = ds$metadata_modified %||% NA_character_,
        resource_name = r$name %||% NA_character_,
        format = r$format %||% NA_character_,
        last_modified = r$last_modified %||% NA_character_,
        url = r$url %||% NA_character_,
        stringsAsFactors = FALSE
      )
    }
  }

  if (length(rows_list) == 0L) {
    return(data.frame(
      dataset_slug = character(),
      dataset_title = character(),
      metadata_modified = character(),
      resource_name = character(),
      format = character(),
      last_modified = character(),
      url = character(),
      stringsAsFactors = FALSE
    ))
  }

  df <- do.call(rbind, rows_list)
  if (!is.null(format_filter)) {
    df <- df[toupper(df$format) %in% toupper(format_filter), , drop = FALSE]
    rownames(df) <- NULL
  }
  df
}

#' List Translink (Northern Ireland) Open Data Resources (Experimental)
#'
#' Queries the OpenDataNI CKAN API (`organization:translink`) without
#' authentication and returns a data.frame of available datasets and resources.
#' This Northern Ireland (Translink / OpenDataNI) data source is optional and
#' experimental.
#'
#' @param format_filter Optional character vector of formats to filter by
#'   (case-insensitive, e.g. `"ZIP"`, `"CSV"`, `"GeoJSON"`).
#'
#' @return A `data.frame` with columns `dataset_slug`, `dataset_title`,
#'   `metadata_modified`, `resource_name`, `format`, `last_modified`, and `url`.
#' @export
uk_ni_list_resources <- function(format_filter = NULL) {
  uk_ni_search_packages(query = "organization:translink", rows = 100L, format_filter = format_filter)
}

#' Download Resources for an OpenDataNI CKAN Package (Experimental)
#'
#' Optional/experimental helper that resolves resources via `package_show` on
#' `admin.opendatani.gov.uk` and downloads them to `dest_dir`. Per-resource
#' errors (such as Cloudflare WAF HTTP 403 blocks on certain Translink timetable
#' ZIPs) are caught and reported as warnings so remaining resources still
#' download cleanly.
#'
#' @param slug OpenDataNI package slug (e.g. `"translink-bus-stop-list"`).
#' @param dest_dir Directory where files will be saved. Defaults to
#'   `uk_get_data_directory(fs::path("ni/opendatani", slug))`.
#' @param format_filter Optional character vector of formats to include.
#' @param overwrite Logical; overwrite existing non-empty files? Defaults to `FALSE`.
#'
#' @return Invisibly returns a character vector of successfully downloaded file
#'   paths.
#' @export
uk_ni_download_package <- function(
  slug,
  dest_dir = uk_get_data_directory(fs::path("ni/opendatani", slug)),
  format_filter = NULL,
  overwrite = FALSE
) {
  req <- httr2::request(
    "https://admin.opendatani.gov.uk/api/3/action/package_show"
  ) |>
    httr2::req_url_query(id = slug) |>
    httr2::req_user_agent(uk_user_agent())

  resp <- httr2::req_perform(req)
  parsed <- httr2::resp_body_json(resp)
  if (!isTRUE(parsed$success)) {
    cli::cli_abort("OpenDataNI package_show failed for {.val {slug}}.")
  }

  resources <- parsed$result$resources
  if (!is.null(format_filter)) {
    resources <- Filter(
      function(r) toupper(r$format %||% "") %in% toupper(format_filter),
      resources
    )
  }

  fs::dir_create(dest_dir, recurse = TRUE)
  out <- character()
  for (i in seq_along(resources)) {
    r <- resources[[i]]
    u <- r$url %||% ""
    if (!nzchar(u)) next
    fname <- basename(sub("\\?.*$", "", u))
    if (!nzchar(fname) || fname == "/") {
      ext <- tolower(r$format %||% "dat")
      fname <- sprintf("resource_%02d.%s", i, ext)
    }
    dest_path <- fs::path(dest_dir, fname)
    is_zip <- identical(toupper(r$format %||% ""), "ZIP") || grepl("\\.zip$", fname, ignore.case = TRUE)
    ok <- tryCatch(
      {
        uk_download_file(url = u, dest_path = dest_path, overwrite = overwrite, check_zip = is_zip)
        TRUE
      },
      error = function(e) {
        cli::cli_warn("Failed downloading OpenDataNI resource {.url {u}}: {conditionMessage(e)}")
        FALSE
      }
    )
    if (isTRUE(ok)) {
      out <- c(out, as.character(dest_path))
    }
  }
  invisible(out)
}

#' Download Latest Translink Timetable ZIP Archives (Experimental)
#'
#' Optional/experimental helper that uses `uk_ni_list_resources()` to resolve
#' the current TransXChange ZIP URLs for Translink Ulsterbus/Goldliner,
#' Metro/Glider, and NI Railways, and downloads them to `dest_dir`. Note that
#' Translink timetable ZIP hosts may enforce Cloudflare WAF checks on automated
#' clients and upstream feed slugs may change over time.
#'
#' @param dest_dir Directory where the ZIP files will be saved. Defaults to
#'   `uk_get_data_directory("ni/translink")`.
#' @param feeds Character vector of feeds to download. Any subset of
#'   `c("ulsterbus", "metro", "rail")`.
#' @param overwrite Logical; overwrite existing non-empty files? Defaults to `FALSE`.
#'
#' @return Invisibly returns a named character vector of downloaded file paths.
#' @export
uk_ni_download_timetables <- function(
  dest_dir = uk_get_data_directory("ni/translink"),
  feeds = c("ulsterbus", "metro", "rail"),
  overwrite = FALSE
) {
  feeds <- match.arg(feeds, several.ok = TRUE)
  fs::dir_create(dest_dir, recurse = TRUE)

  slug_map <- c(
    ulsterbus = "ulsterbus-and-goldline-timetable-data-from-08-11-2023",
    metro = "metro-timetable-data-valid-from-18-june-until-31-august-2016",
    rail = "nir20160126v2"
  )

  res <- uk_ni_list_resources(format_filter = "ZIP")
  out <- character()

  for (feed in feeds) {
    slug <- unname(slug_map[feed])
    hit <- res[res$dataset_slug == slug, , drop = FALSE]
    if (nrow(hit) == 0L) {
      cli::cli_warn("No ZIP resource found for Translink feed {.val {feed}}.")
      next
    }
    url <- hit$url[1L]
    dest_path <- fs::path(dest_dir, paste0(Sys.Date(), "_", basename(url)))
    ok <- tryCatch(
      {
        uk_download_file(url = url, dest_path = dest_path, overwrite = overwrite, check_zip = TRUE)
        TRUE
      },
      error = function(e) {
        cli::cli_warn("Translink {.val {feed}} download failed ({conditionMessage(e)}).")
        FALSE
      }
    )
    if (isTRUE(ok)) {
      out[feed] <- as.character(dest_path)
    }
  }

  invisible(out)
}
