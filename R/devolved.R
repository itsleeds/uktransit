#' Download a Dataset from the StatsWales REST API v1
#'
#' Downloads a dataset directly from `https://api.stats.gov.wales/v1/` in CSV
#' or JSON format without authentication.
#'
#' @param dataset_id StatsWales dataset UUID (e.g.
#'   `"2e94cd73-7ed8-453c-b59c-f8a8be235f3a"` for passenger journeys on local
#'   bus services).
#' @param format Output format: `"csv"` (default) or `"json"`.
#' @param dest_dir Local directory to save files. Defaults to
#'   `uk_get_data_directory("wales/statswales")`.
#' @param filename Optional output filename. Defaults to
#'   `"statswales_<dataset_id>.<format>"`.
#' @param overwrite Logical; overwrite existing non-empty file? Defaults to `FALSE`.
#'
#' @return Invisibly returns the path to the downloaded file.
#' @export
uk_statswales_download <- function(
  dataset_id,
  format = c("csv", "json"),
  dest_dir = uk_get_data_directory("wales/statswales"),
  filename = NULL,
  overwrite = FALSE
) {
  format <- match.arg(format)
  url <- sprintf("https://api.stats.gov.wales/v1/%s/download/%s", dataset_id, format)
  if (is.null(filename)) {
    filename <- sprintf("statswales_%s.%s", dataset_id, format)
  }
  dest_path <- fs::path(dest_dir, filename)
  uk_download_file(url = url, dest_path = dest_path, overwrite = overwrite)
}

#' Download a Dataset from the NISRA PxStat Open API
#'
#' Downloads a tidy CSV matrix from `https://ws-data.nisra.gov.uk/` without
#' authentication (e.g. `"JOURMONTH"`, `"BUSFUEL"`, `"NIMDM17T5"`).
#'
#' @param matrix NISRA PxStat matrix code (e.g. `"JOURMONTH"`).
#' @param dest_dir Local directory to save files. Defaults to
#'   `uk_get_data_directory("ni/nisra")`.
#' @param filename Optional output filename. Defaults to `"nisra_<matrix>.csv"`.
#' @param overwrite Logical; overwrite existing non-empty file? Defaults to `FALSE`.
#'
#' @return Invisibly returns the path to the downloaded CSV file.
#' @export
uk_nisra_download <- function(
  matrix,
  dest_dir = uk_get_data_directory("ni/nisra"),
  filename = NULL,
  overwrite = FALSE
) {
  url <- sprintf(
    "https://ws-data.nisra.gov.uk/public/api.restful/PxStat.Data.Cube_API.ReadDataset/%s/CSV/1.0/en",
    matrix
  )
  if (is.null(filename)) {
    filename <- sprintf("nisra_%s.csv", matrix)
  }
  dest_path <- fs::path(dest_dir, filename)
  uk_download_file(url = url, dest_path = dest_path, overwrite = overwrite)
}

#' List Scottish Transport Statistics Workbooks on transport.gov.scot
#'
#' Scrapes spreadsheet links (`.xlsx`, `.xls`, `.ods`) from the Transport
#' Scotland *Scottish Transport Statistics* publication page.
#'
#' @param year Publication edition year (default `2025`).
#'
#' @return A `data.frame` with columns `title`, `filename`, and `url`.
#' @export
uk_scotland_sts_list <- function(year = 2025) {
  page_url <- sprintf(
    "https://www.transport.gov.scot/publication/scottish-transport-statistics-%d/",
    as.integer(year)
  )
  resp <- httr2::request(page_url) |>
    httr2::req_user_agent(uk_user_agent()) |>
    httr2::req_retry(max_tries = 4L) |>
    httr2::req_perform()

  doc <- xml2::read_html(httr2::resp_body_string(resp))
  anchors <- xml2::xml_find_all(doc, "//a[@href]")
  hrefs <- xml2::xml_attr(anchors, "href")
  texts <- trimws(xml2::xml_text(anchors))

  keep <- grepl("\\.(xlsx?|ods)(\\?.*)?$", hrefs, ignore.case = TRUE)
  hrefs <- hrefs[keep]
  texts <- texts[keep]
  if (length(hrefs) == 0L) {
    return(data.frame(title = character(), filename = character(), url = character(), stringsAsFactors = FALSE))
  }

  urls <- ifelse(
    grepl("^https?://", hrefs),
    hrefs,
    paste0("https://www.transport.gov.scot", ifelse(startsWith(hrefs, "/"), hrefs, paste0("/", hrefs)))
  )
  urls <- sub("\\?.*$", "", urls)
  df <- data.frame(
    title = texts,
    filename = basename(urls),
    url = urls,
    stringsAsFactors = FALSE
  )
  df[!duplicated(df$url), , drop = FALSE]
}

#' Download Scottish Transport Statistics Workbooks
#'
#' Lists spreadsheets via `uk_scotland_sts_list()` and downloads matching
#' workbooks to `dest_dir`.
#'
#' @param year Publication edition year (default `2025`).
#' @param pattern Optional regular expression matched against `filename` or `title`.
#' @param dest_dir Local directory to save files. Defaults to
#'   `uk_get_data_directory(paste0("scotland/sts_", year))`.
#' @param overwrite Logical; overwrite existing non-empty files? Defaults to `FALSE`.
#' @param throttle_sec Delay in seconds between downloads (default `0.2`).
#'
#' @return Invisibly returns a character vector of downloaded file paths.
#' @export
uk_scotland_sts_download <- function(
  year = 2025,
  pattern = NULL,
  dest_dir = uk_get_data_directory(paste0("scotland/sts_", as.integer(year))),
  overwrite = FALSE,
  throttle_sec = 0.2
) {
  tbl <- uk_scotland_sts_list(year = year)
  if (!is.null(pattern) && nrow(tbl) > 0L) {
    hit <- grepl(pattern, tbl$filename, ignore.case = TRUE) |
      grepl(pattern, tbl$title, ignore.case = TRUE)
    tbl <- tbl[hit, , drop = FALSE]
  }
  if (nrow(tbl) == 0L) {
    cli::cli_warn("No Scottish Transport Statistics files matched for {year}.")
    return(invisible(character()))
  }

  fs::dir_create(dest_dir, recurse = TRUE)
  out <- character()
  for (i in seq_len(nrow(tbl))) {
    dest_path <- fs::path(dest_dir, tbl$filename[i])
    uk_download_file(
      url = tbl$url[i],
      dest_path = dest_path,
      overwrite = overwrite,
      throttle_sec = if (i > 1L) throttle_sec else 0
    )
    out <- c(out, as.character(dest_path))
  }
  invisible(out)
}

tfgm_feed_urls <- function() {
  c(
    gtfs = "https://odata.tfgm.com/opendata/downloads/TfGMgtfsnew.zip",
    metrolink_map = "https://odata.tfgm.com/opendata/downloads/MetrolinkMapData/GM_Metrolink_MapData.zip",
    bus_route_maps = "https://odata.tfgm.com/opendata/downloads/BusRouteMaps/BusRouteMapData.zip",
    bee_network = "https://odata.tfgm.com/opendata/downloads/BeeNetwork/BeeNetwork.zip",
    gmal_latest = "https://odata.tfgm.com/opendata/downloads/GMAL/GMAL_TfGMOpenData.zip",
    gmpte_cif = "https://odata.tfgm.com/opendata/downloads/GMPTE_CIF.zip",
    metrolink_fares = "https://odata.tfgm.com/opendata/downloads/MetrolinkFaresTable.xlsx",
    metrolink_facilities = "https://odata.tfgm.com/opendata/downloads/Metrolink_Station_Facilities.xlsx"
  )
}

#' Download TfGM (Greater Manchester) Open Data Feeds
#'
#' Downloads unauthenticated Transport for Greater Manchester (TfGM) GTFS,
#' Metrolink GIS, bus route GIS, Bee Network, and accessibility feeds from
#' `odata.tfgm.com`.
#'
#' @param feeds Character vector of feed keys from `c("gtfs", "metrolink_map",
#'   "bus_route_maps", "bee_network", "gmal_latest", "gmpte_cif",
#'   "metrolink_fares", "metrolink_facilities")`.
#' @param dest_dir Local directory to save files. Defaults to
#'   `uk_get_data_directory("tfgm")`.
#' @param overwrite Logical; overwrite existing non-empty files? Defaults to `FALSE`.
#'
#' @return Invisibly returns a named character vector of downloaded file paths.
#' @export
uk_tfgm_download <- function(
  feeds = names(tfgm_feed_urls()),
  dest_dir = uk_get_data_directory("tfgm"),
  overwrite = FALSE
) {
  urls <- tfgm_feed_urls()
  feeds <- match.arg(feeds, choices = names(urls), several.ok = TRUE)

  out <- character()
  for (f in feeds) {
    u <- unname(urls[f])
    fname <- basename(u)
    dest_path <- fs::path(dest_dir, fname)
    uk_download_file(
      url = u,
      dest_path = dest_path,
      overwrite = overwrite,
      check_zip = grepl("\\.zip$", fname, ignore.case = TRUE)
    )
    out[f] <- as.character(dest_path)
  }
  invisible(out)
}

#' Download TfGM Greater Manchester Accessibility Levels (GMAL) Historical Archive
#'
#' Queries `data.gov.uk` CKAN (`gm-accessibility-levels`) to discover all
#' monthly GMAL ZIP snapshots (May 2014–present) and downloads them to `dest_dir`.
#'
#' @param dest_dir Local directory to save archive ZIPs. Defaults to
#'   `uk_get_data_directory("tfgm/gmal_archive")`.
#' @param overwrite Logical; overwrite existing non-empty files? Defaults to `FALSE`.
#' @param throttle_sec Delay in seconds between downloads (default `0.5`).
#'
#' @return Invisibly returns a character vector of downloaded file paths.
#' @export
uk_tfgm_gmal_archive <- function(
  dest_dir = uk_get_data_directory("tfgm/gmal_archive"),
  overwrite = FALSE,
  throttle_sec = 0.5
) {
  resp <- httr2::request("https://data.gov.uk/api/action/package_show") |>
    httr2::req_url_query(id = "gm-accessibility-levels") |>
    httr2::req_user_agent(uk_user_agent()) |>
    httr2::req_retry(max_tries = 4L) |>
    httr2::req_perform()

  parsed <- httr2::resp_body_json(resp)
  if (!isTRUE(parsed$success)) {
    cli::cli_abort("data.gov.uk package_show failed for gm-accessibility-levels.")
  }

  resources <- parsed$result$resources
  urls <- unique(vapply(resources, function(r) r$url %||% "", character(1)))
  urls <- urls[grepl("\\.zip$", urls, ignore.case = TRUE)]

  fs::dir_create(dest_dir, recurse = TRUE)
  out <- character()
  for (i in seq_along(urls)) {
    u <- urls[i]
    dest_path <- fs::path(dest_dir, basename(sub("\\?.*$", "", u)))
    ok <- tryCatch(
      {
        uk_download_file(
          url = u,
          dest_path = dest_path,
          overwrite = overwrite,
          throttle_sec = if (i > 1L) throttle_sec else 0,
          check_zip = TRUE
        )
        TRUE
      },
      error = function(e) {
        cli::cli_warn("Failed downloading GMAL resource {.url {u}}: {conditionMessage(e)}")
        FALSE
      }
    )
    if (isTRUE(ok)) {
      out <- c(out, as.character(dest_path))
    }
  }
  invisible(out)
}
