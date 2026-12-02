parse_orr_sitemap_html <- function(html_text) {
  doc <- xml2::read_html(html_text)
  anchors <- xml2::xml_find_all(doc, "//a[@href]")
  hrefs <- xml2::xml_attr(anchors, "href")
  texts <- trimws(xml2::xml_text(anchors))

  keep <- grepl("^/statistics/.*table-[0-9a-zA-Z]+", hrefs)
  hrefs <- hrefs[keep]
  texts <- texts[keep]

  if (length(hrefs) == 0L) {
    return(data.frame(
      table_id = character(),
      title = character(),
      page_url = character(),
      stringsAsFactors = FALSE
    ))
  }

  table_ids <- sub("^.*table-([0-9a-zA-Z]+).*$", "\\1", hrefs)
  page_urls <- paste0("https://dataportal.orr.gov.uk", hrefs)
  df <- data.frame(
    table_id = table_ids,
    title = texts,
    page_url = page_urls,
    stringsAsFactors = FALSE
  )
  df[!duplicated(df$page_url), , drop = FALSE]
}

#' List Static Statistical Tables on the ORR Data Portal
#'
#' Parses `https://dataportal.orr.gov.uk/about-this-site/sitemap` to list all
#' Office of Rail and Road (ORR) statistical table pages without hardcoding
#' volatile `/media/<id>/` hashes.
#'
#' @return A `data.frame` with columns `table_id`, `title`, and `page_url`.
#' @export
uk_orr_list_tables <- function() {
  resp <- httr2::request("https://dataportal.orr.gov.uk/about-this-site/sitemap") |>
    httr2::req_user_agent(uk_user_agent()) |>
    httr2::req_retry(max_tries = 4L) |>
    httr2::req_perform()

  parse_orr_sitemap_html(httr2::resp_body_string(resp))
}

#' Resolve Downloadable File URLs from an ORR Table Page
#'
#' Fetches an ORR table landing page and extracts direct `/media/` download
#' URLs for `.ods`, `.csv`, and `.xlsx` files.
#'
#' @param page_url Full URL to an ORR table page (e.g. from `uk_orr_list_tables()`).
#'
#' @return Character vector of direct download URLs.
#' @export
uk_orr_resolve_table_files <- function(page_url) {
  resp <- httr2::request(page_url) |>
    httr2::req_user_agent(uk_user_agent()) |>
    httr2::req_retry(max_tries = 4L) |>
    httr2::req_perform()

  html_text <- httr2::resp_body_string(resp)
  doc <- xml2::read_html(html_text)
  hrefs <- xml2::xml_attr(xml2::xml_find_all(doc, "//a[@href]"), "href")
  hits <- hrefs[grepl("/media/[^\"']+\\.(ods|csv|xlsx)(\\?.*)?$", hrefs, ignore.case = TRUE)]
  hits <- sub("\\?.*$", "", hits)
  hits <- ifelse(
    grepl("^https?://", hits),
    hits,
    paste0("https://dataportal.orr.gov.uk", ifelse(startsWith(hits, "/"), hits, paste0("/", hits)))
  )
  unique(hits)
}

#' Download Static Statistical Table(s) from the ORR Data Portal
#'
#' Resolves and downloads static ODS/CSV/XLSX tables from `dataportal.orr.gov.uk`.
#'
#' @param table_id Table ID(s) such as `"1415"`, `"1595"`, `"1220"`, or `"all"`
#'   to download all tables listed on the ORR sitemap.
#' @param dest_dir Local directory to save files. Defaults to
#'   `uk_get_data_directory("orr/tables")`.
#' @param overwrite Logical; overwrite existing non-empty files? Defaults to `FALSE`.
#' @param throttle_sec Delay in seconds between page/file requests (default `0.3`).
#'
#' @return Invisibly returns a character vector of downloaded file paths.
#' @export
uk_orr_download_table <- function(
  table_id,
  dest_dir = uk_get_data_directory("orr/tables"),
  overwrite = FALSE,
  throttle_sec = 0.3
) {
  tbls <- uk_orr_list_tables()
  if (!identical(tolower(table_id), "all")) {
    tbls <- tbls[tolower(tbls$table_id) %in% tolower(as.character(table_id)), , drop = FALSE]
  }
  if (nrow(tbls) == 0L) {
    cli::cli_warn("No ORR table pages matched {.val {table_id}}.")
    return(invisible(character()))
  }

  fs::dir_create(dest_dir, recurse = TRUE)
  out <- character()
  for (i in seq_len(nrow(tbls))) {
    if (i > 1L && throttle_sec > 0) {
      Sys.sleep(throttle_sec)
    }
    urls <- tryCatch(
      uk_orr_resolve_table_files(tbls$page_url[i]),
      error = function(e) {
        cli::cli_warn("Failed resolving ORR page {.url {tbls$page_url[i]}}: {conditionMessage(e)}")
        character()
      }
    )
    if (length(urls) == 0L) {
      next
    }
    for (u in urls) {
      fname <- basename(u)
      dest_path <- fs::path(dest_dir, fname)
      ok <- tryCatch(
        {
          uk_download_file(url = u, dest_path = dest_path, overwrite = overwrite)
          TRUE
        },
        error = function(e) {
          cli::cli_warn("Failed downloading ORR file {.url {u}}: {conditionMessage(e)}")
          FALSE
        }
      )
      if (isTRUE(ok)) {
        out <- c(out, as.character(dest_path))
      }
    }
  }
  invisible(out)
}

parse_orr_api_metadata <- function(parsed) {
  if (!is.null(parsed$dataRows) && is.list(parsed$dataRows) && length(parsed$dataRows) > 0L) {
    cols <- unlist(parsed$columnNames %||% c("theme", "table", "api_table_name", "description", "row_count", "last_updated"))
    rows <- lapply(parsed$dataRows, function(r) {
      vals <- vapply(r, function(v) if (is.null(v)) NA_character_ else as.character(v), character(1))
      stats_row <- as.list(vals)
      names(stats_row) <- cols[seq_along(vals)]
      as.data.frame(stats_row, stringsAsFactors = FALSE)
    })
    return(do.call(rbind, rows))
  }
  data.frame(theme = character(), table = character(), description = character(), stringsAsFactors = FALSE)
}

#' List Periodic Tables Available in the ORR Data API
#'
#' Queries `https://api.dataportal.orr.gov.uk/api/metadata` without
#' authentication and returns all available `(theme, table)` combinations.
#'
#' @return A `data.frame` of available ORR API themes and tables.
#' @export
uk_orr_api_list <- function() {
  resp <- httr2::request("https://api.dataportal.orr.gov.uk/api/metadata") |>
    httr2::req_user_agent(uk_user_agent()) |>
    httr2::req_retry(max_tries = 4L) |>
    httr2::req_perform()

  parsed <- httr2::resp_body_json(resp)
  parse_orr_api_metadata(parsed)
}

#' Download a Periodic Table from the ORR Data API
#'
#' Downloads a periodic table from `api.dataportal.orr.gov.uk` in CSV (`POST
#' /api/data/query`) or JSON (`GET /api/tables/{theme}/{table}`) format.
#'
#' Note: When `format = "csv"`, the ORR API prepends a 1-line metadata preamble
#' before the CSV column headers (`skip = 1` when reading with `readr::read_csv()`),
#' and uses `[u]`, `[z]`, `[c]` for suppressed/missing values.
#'
#' @param theme ORR API theme name (e.g. `"performance"`, `"usage"`).
#' @param table ORR API table ID (e.g. `"3130a"`, `"3184"`, `"1214"`).
#' @param format Output format: `"csv"` (default) or `"json"`.
#' @param dest_dir Local directory to save the file. Defaults to
#'   `uk_get_data_directory("orr/api")`.
#' @param filename Optional output filename. Defaults to
#'   `"orr_<theme>_<table>.<format>"`.
#' @param overwrite Logical; overwrite existing non-empty file? Defaults to `FALSE`.
#'
#' @return Invisibly returns the path to the downloaded file.
#' @export
uk_orr_api_download <- function(
  theme,
  table,
  format = c("csv", "json"),
  dest_dir = uk_get_data_directory("orr/api"),
  filename = NULL,
  overwrite = FALSE
) {
  format <- match.arg(format)
  if (is.null(filename)) {
    filename <- sprintf("orr_%s_%s.%s", theme, table, format)
  }
  dest_path <- as.character(fs::path(dest_dir, filename))
  fs::dir_create(dest_dir, recurse = TRUE)

  if (!isTRUE(overwrite) && fs::file_exists(dest_path) && as.numeric(fs::file_size(dest_path)) > 0) {
    cli::cli_inform("Skipping existing {.path {dest_path}}.")
    return(invisible(dest_path))
  }

  if (identical(format, "json")) {
    url <- sprintf("https://api.dataportal.orr.gov.uk/api/tables/%s/%s", theme, table)
    return(uk_download_file(
      url = url,
      dest_path = dest_path,
      overwrite = overwrite,
      headers = list(Accept = "application/json")
    ))
  }

  part_path <- paste0(dest_path, ".part")
  on.exit({
    if (fs::file_exists(part_path)) try(fs::file_delete(part_path), silent = TRUE)
  }, add = TRUE)

  cli::cli_inform("Querying ORR API {.val {theme}/{table}} (csv) to {.path {dest_path}}...")
  httr2::request("https://api.dataportal.orr.gov.uk/api/data/query") |>
    httr2::req_user_agent(uk_user_agent()) |>
    httr2::req_headers(Accept = "text/csv") |>
    httr2::req_body_json(list(theme = as.character(theme), table = as.character(table))) |>
    httr2::req_timeout(600) |>
    httr2::req_retry(max_tries = 4L) |>
    httr2::req_perform(path = part_path)

  if (!fs::file_exists(part_path) || as.numeric(fs::file_size(part_path)) == 0) {
    cli::cli_abort("ORR API returned empty response for {.val {theme}/{table}}.")
  }
  if (fs::file_exists(dest_path)) fs::file_delete(dest_path)
  fs::file_move(part_path, dest_path)

  size_mb <- round(as.numeric(fs::file_size(dest_path)) / 1024^2, 2)
  cli::cli_inform("Saved {.path {dest_path}} ({size_mb} MB).")
  invisible(dest_path)
}
