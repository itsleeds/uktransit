#' List Translink (Northern Ireland) Open Data Resources
#'
#' Queries the OpenDataNI CKAN API (`organization:translink`) without
#' authentication and returns a data.frame of available datasets and resources.
#'
#' Dynamically resolving URLs via CKAN is important because Translink keeps
#' static dataset slugs (e.g., `nir20160126v2`) while changing resource
#' filenames on every timetable release.
#'
#' @param format_filter Optional character vector of formats to filter by
#'   (case-insensitive, e.g. `"ZIP"`, `"CSV"`, `"GeoJSON"`).
#'
#' @return A `data.frame` with columns `dataset_slug`, `dataset_title`,
#'   `metadata_modified`, `resource_name`, `format`, `last_modified`, and `url`.
#' @export
uk_ni_list_resources <- function(format_filter = NULL) {
  req <- httr2::request(
    "https://admin.opendatani.gov.uk/api/3/action/package_search"
  ) |>
    httr2::req_url_query(q = "organization:translink", rows = 100) |>
    httr2::req_user_agent("uktransit (https://github.com/itsleeds/uktransit)")

  resp <- httr2::req_perform(req)
  parsed <- httr2::resp_body_json(resp)

  if (!isTRUE(parsed$success)) {
    cli::cli_abort("OpenDataNI CKAN API returned success = FALSE.")
  }

  rows <- list()
  for (ds in parsed$result$results) {
    for (r in ds$resources) {
      rows[[length(rows) + 1L]] <- data.frame(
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

  df <- do.call(rbind, rows)
  if (!is.null(format_filter)) {
    df <- df[toupper(df$format) %in% toupper(format_filter), , drop = FALSE]
    rownames(df) <- NULL
  }
  df
}

#' Download Latest Translink Timetable ZIP Archives
#'
#' Uses `uk_ni_list_resources()` to resolve the current TransXChange ZIP URLs
#' for Translink Ulsterbus/Goldliner, Metro/Glider, and NI Railways, and
#' downloads them to `dest_dir`.
#'
#' @param dest_dir Directory where the ZIP files will be saved.
#' @param feeds Character vector of feeds to download. Any subset of
#'   `c("ulsterbus", "metro", "rail")`.
#'
#' @return Invisibly returns a named character vector of downloaded file paths.
#' @export
uk_ni_download_timetables <- function(
  dest_dir = tempdir(),
  feeds = c("ulsterbus", "metro", "rail")
) {
  feeds <- match.arg(feeds, several.ok = TRUE)
  fs::dir_create(dest_dir)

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
    cli::cli_inform("Downloading Translink {feed} from {.url {url}}...")
    httr2::request(url) |>
      httr2::req_user_agent("uktransit (https://github.com/itsleeds/uktransit)") |>
      httr2::req_perform(path = dest_path)

    size_mb <- round(as.numeric(fs::file_size(dest_path)) / 1024^2, 2)
    cli::cli_inform("Saved {.path {dest_path}} ({size_mb} MB).")
    out[feed] <- as.character(dest_path)
  }

  invisible(out)
}
