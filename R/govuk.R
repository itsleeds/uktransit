#' Verified GOV.UK Content API Slugs for DfT Public Transport Datasets
#'
#' Returns a named character vector mapping short keys to canonical GOV.UK
#' paths accepted by `uk_govuk_list_attachments()` and `uk_govuk_download()`.
#'
#' @return Named character vector of GOV.UK relative paths.
#' @export
uk_dft_slugs <- function() {
  c(
    bus = "government/statistical-data-sets/bus-statistics-data-tables",
    bus_faster = "government/statistics/developing-faster-indicators-of-transport-activity",
    lrt = "government/statistical-data-sets/light-rail-and-tram-statistics-lrt",
    tsgb_modal = "government/statistical-data-sets/tsgb01-modal-comparisons",
    tsgb_expenditure = "government/statistical-data-sets/transport-expenditure-tsgb13",
    rai01 = "government/statistical-data-sets/rai01-length-of-route-distance-travelled-age-of-stock",
    rai02 = "government/statistical-data-sets/rai02-capacity-and-overcrowding",
    spas = "government/statistical-data-sets/sea-passenger-statistics-spas",
    connectivity = "government/publications/transport-connectivity-metric",
    jts = "government/statistical-data-sets/journey-time-statistics-data-tables-jts",
    nts01 = "government/statistical-data-sets/nts01-average-number-of-trips-made-and-distance-travelled",
    nts03 = "government/statistical-data-sets/nts03-modal-comparisons",
    nts04 = "government/statistical-data-sets/nts04-purpose-of-trips",
    nts05 = "government/statistical-data-sets/nts05-trips",
    nts06 = "government/statistical-data-sets/nts06-age-gender-and-modal-breakdown",
    nts07 = "government/statistical-data-sets/nts07-car-ownership-and-access",
    nts08 = "government/statistical-data-sets/nts08-availability-and-distance-from-key-local-services",
    nts99 = "government/statistical-data-sets/nts99-travel-by-region-and-area-type-of-residence",
    nts_ca = "government/statistical-data-sets/national-travel-survey-combined-authority-estimates"
  )
}

resolve_govuk_slug <- function(slug) {
  slugs <- uk_dft_slugs()
  if (slug %in% names(slugs)) {
    return(list(key = slug, path = unname(slugs[slug])))
  }
  clean_path <- sub("^https?://(www\\.)?gov\\.uk/", "", slug)
  clean_path <- sub("^/", "", clean_path)
  list(key = basename(clean_path), path = clean_path)
}

#' List Downloadable Attachments for a GOV.UK Statistical Dataset
#'
#' Queries the unauthenticated GOV.UK Content API
#' (`https://www.gov.uk/api/content/<path>`) and extracts all downloadable
#' file attachments (`details$attachments`), avoiding brittle HTML scraping
#' when `assets.publishing.service.gov.uk` media hashes change.
#'
#' @param slug Either a short key from `uk_dft_slugs()` (e.g. `"bus"`, `"lrt"`,
#'   `"nts03"`) or a full GOV.UK content path.
#'
#' @return A `data.frame` with columns `title`, `filename`, `content_type`,
#'   `file_size`, `url`, and `updated_at`.
#' @export
uk_govuk_list_attachments <- function(slug) {
  resolved <- resolve_govuk_slug(slug)
  api_url <- sprintf("https://www.gov.uk/api/content/%s", resolved$path)

  resp <- httr2::request(api_url) |>
    httr2::req_user_agent(uk_user_agent()) |>
    httr2::req_retry(max_tries = 4L) |>
    httr2::req_perform()

  parsed <- httr2::resp_body_json(resp)
  atts <- parsed$details$attachments

  if (is.null(atts) || length(atts) == 0L) {
    # Fallback: scan details$documents HTML snippets if attachments is empty
    docs_html <- paste(unlist(parsed$details$documents %||% list()), collapse = "\n")
    urls <- regmatches(
      docs_html,
      gregexpr("https://assets\\.publishing\\.service\\.gov\\.uk/[^\"'<> ]+", docs_html)
    )[[1L]]
    urls <- unique(urls)
    if (length(urls) == 0L) {
      return(data.frame(
        title = character(),
        filename = character(),
        content_type = character(),
        file_size = numeric(),
        url = character(),
        updated_at = character(),
        stringsAsFactors = FALSE
      ))
    }
    return(data.frame(
      title = basename(urls),
      filename = basename(urls),
      content_type = NA_character_,
      file_size = NA_real_,
      url = urls,
      updated_at = parsed$public_updated_at %||% NA_character_,
      stringsAsFactors = FALSE
    ))
  }

  rows <- lapply(atts, function(a) {
    u <- a$url %||% NA_character_
    fname <- a$filename %||% if (!is.na(u)) basename(sub("\\?.*$", "", u)) else NA_character_
    data.frame(
      title = a$title %||% NA_character_,
      filename = fname,
      content_type = a$content_type %||% NA_character_,
      file_size = as.numeric(a$file_size %||% NA_real_),
      url = u,
      updated_at = parsed$public_updated_at %||% NA_character_,
      stringsAsFactors = FALSE
    )
  })
  df <- do.call(rbind, rows)
  df[!is.na(df$url) & nzchar(df$url), , drop = FALSE]
}

#' Download Attachments from a GOV.UK Statistical Dataset
#'
#' Resolves current attachment URLs via `uk_govuk_list_attachments()` and
#' downloads matching files into `dest_dir`.
#'
#' @param slug Short key from `uk_dft_slugs()` or GOV.UK path.
#' @param pattern Optional regular expression matched against `filename` (e.g.
#'   `"^bus01\\.ods$"`). If `NULL`, downloads all attachments.
#' @param dest_dir Local directory to save downloaded files. Defaults to
#'   `uk_get_data_directory(fs::path("dft", key))`.
#' @param overwrite Logical; overwrite existing non-empty files? Defaults to `FALSE`.
#' @param throttle_sec Delay in seconds between file downloads (default `0.2`).
#'
#' @return Invisibly returns a character vector of downloaded file paths.
#' @export
uk_govuk_download <- function(
  slug,
  pattern = NULL,
  dest_dir = NULL,
  overwrite = FALSE,
  throttle_sec = 0.2
) {
  resolved <- resolve_govuk_slug(slug)
  if (is.null(dest_dir)) {
    dest_dir <- uk_get_data_directory(fs::path("dft", resolved$key))
  }

  atts <- uk_govuk_list_attachments(slug)
  if (!is.null(pattern) && nrow(atts) > 0L) {
    atts <- atts[grepl(pattern, atts$filename, ignore.case = TRUE), , drop = FALSE]
  }
  if (nrow(atts) == 0L) {
    cli::cli_warn("No matching GOV.UK attachments found for {.val {slug}}.")
    return(invisible(character()))
  }

  fs::dir_create(dest_dir, recurse = TRUE)
  out <- character()
  for (i in seq_len(nrow(atts))) {
    fname <- atts$filename[i]
    dest_path <- fs::path(dest_dir, fname)
    is_zip <- grepl("\\.zip$", fname, ignore.case = TRUE)
    uk_download_file(
      url = atts$url[i],
      dest_path = dest_path,
      overwrite = overwrite,
      throttle_sec = if (i > 1L) throttle_sec else 0,
      check_zip = is_zip
    )
    out <- c(out, as.character(dest_path))
  }
  invisible(out)
}
