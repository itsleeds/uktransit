#!/usr/bin/env Rscript
# Extract unified TfL annual station entry/exit counts (2007-2025) from
# London Datastore em8qy (.xls, 2007-2017) and TfL S3 Annual Station Counts (.xlsx, 2017-2025).

if (requireNamespace("pkgload", quietly = TRUE) && file.exists("DESCRIPTION")) {
  pkgload::load_all(".", quiet = TRUE)
} else {
  library(uktransit)
}

bronze_dir <- uk_get_data_directory()
silver_dir <- uk_get_parquet_directory()
fs::dir_create(silver_dir, recurse = TRUE)

out_rows <- list()

# 1. London Datastore em8qy XLS (2007-2016; 2017 is also in Annual Station Counts)
xls_path <- fs::path(bronze_dir, "tfl/london_datastore/em8qy/multi-year-station-entry-and-exit-figures.xls")
if (fs::file_exists(xls_path)) {
  shs <- readxl::excel_sheets(xls_path)
  for (sh in shs[grepl("^[0-9]{4} Entry & Exit$", shs)]) {
    yr <- as.integer(substr(sh, 1L, 4L))
    if (yr >= 2017L) next # prefer 2017-2025 Annual Station Counts with Mode & MASC
    df <- suppressMessages(readxl::read_excel(xls_path, sheet = sh, col_names = FALSE))
    hdr_idx <- which(apply(df, 1L, function(r) any(grepl("^nlc$", trimws(as.character(r)), ignore.case = TRUE))))[1L]
    if (is.na(hdr_idx)) next
    sub_df <- df[(hdr_idx + 1L):nrow(df), , drop = FALSE]
    nlc <- suppressWarnings(as.integer(sub_df[[1L]]))
    st <- trimws(as.character(sub_df[[2L]]))
    bor <- trimws(as.character(sub_df[[3L]]))
    ann_m <- suppressWarnings(as.numeric(sub_df[[ncol(sub_df)]]))
    keep <- !is.na(nlc) & !is.na(st) & nzchar(st) & !is.na(ann_m)
    if (any(keep)) {
      out_rows[[length(out_rows) + 1L]] <- data.frame(
        year = yr,
        mode = "LU",
        nlc = as.character(nlc[keep]),
        station_code = NA_character_,
        station_name = st[keep],
        borough = bor[keep],
        annual_entries_exits = round(ann_m[keep] * 1e6),
        source = "london_datastore_em8qy",
        stringsAsFactors = FALSE
      )
    }
  }
}

# 2. TfL S3 Annual Station Counts XLSX (2017-2025)
asc_files <- sort(list.files(
  fs::path(bronze_dir, "tfl/crowding/Annual Station Counts"),
  pattern = "Annualised.*\\.xlsx$",
  recursive = TRUE,
  full.names = TRUE
))

for (f in asc_files) {
  yr <- suppressWarnings(as.integer(sub("^.*(20[0-9]{2}).*$", "\\1", basename(f))))
  shs <- readxl::excel_sheets(f)
  target_sh <- if ("Annualised" %in% shs) "Annualised" else shs[1L]
  df <- suppressMessages(readxl::read_excel(f, sheet = target_sh, col_names = FALSE))
  hdr_idx <- which(apply(df, 1L, function(r) any(grepl("^Station$", trimws(as.character(r)), ignore.case = TRUE))))[1L]
  if (is.na(hdr_idx)) next
  # Data starts after optional sub-header row (Entries/Exits row)
  start_idx <- hdr_idx + 1L
  while (start_idx <= nrow(df) && is.na(suppressWarnings(as.numeric(df[[2L]][start_idx])))) {
    start_idx <- start_idx + 1L
  }
  if (start_idx > nrow(df)) next
  sub_df <- df[start_idx:nrow(df), , drop = FALSE]
  mode <- trimws(as.character(sub_df[[1L]]))
  nlc <- trimws(as.character(sub_df[[2L]]))
  masc <- trimws(as.character(sub_df[[3L]]))
  st <- trimws(as.character(sub_df[[4L]]))
  ann <- suppressWarnings(as.numeric(sub_df[[ncol(sub_df)]]))
  keep <- !is.na(st) & nzchar(st) & !is.na(ann) & !grepl("^total", st, ignore.case = TRUE)
  if (any(keep)) {
    out_rows[[length(out_rows) + 1L]] <- data.frame(
      year = yr,
      mode = mode[keep],
      nlc = nlc[keep],
      station_code = masc[keep],
      station_name = st[keep],
      borough = NA_character_,
      annual_entries_exits = round(ann[keep]),
      source = paste0("tfl_s3_annual_", yr),
      stringsAsFactors = FALSE
    )
  }
}

res <- do.call(rbind, out_rows)
out_csv <- fs::path(silver_dir, "tmp_tfl_station_counts.csv")
readr::write_csv(res, out_csv)
message("Wrote ", nrow(res), " rows (", min(res$year), "-", max(res$year), ") to ", out_csv)
