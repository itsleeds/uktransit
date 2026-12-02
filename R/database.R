#' Locate the DuckDB CLI Binary
#'
#' Finds the `duckdb` command-line executable on `PATH` or at
#' `/home/rbn/bin/duckdb`.
#'
#' @return Character string path to `duckdb`, or aborts if not found.
#' @export
uk_duckdb_bin <- function() {
  bin <- Sys.which("duckdb")
  if (!nzchar(bin) && fs::file_exists("/home/rbn/bin/duckdb")) {
    bin <- "/home/rbn/bin/duckdb"
  }
  if (!nzchar(bin)) {
    cli::cli_abort("DuckDB CLI binary not found on PATH or at /home/rbn/bin/duckdb.")
  }
  unname(as.character(bin))
}

run_duckdb_sql <- function(sql_text, db_path = ":memory:") {
  bin <- uk_duckdb_bin()
  sql_file <- tempfile(fileext = ".sql")
  on.exit(if (fs::file_exists(sql_file)) fs::file_delete(sql_file), add = TRUE)
  writeLines(sql_text, sql_file)
  args <- c("-dark-mode", "-bail", "-batch", "-list", "-noheader")
  if (!identical(db_path, ":memory:")) {
    args <- c(args, as.character(db_path))
  }
  out <- system2(bin, args = args, stdin = sql_file, stdout = TRUE, stderr = TRUE)
  status <- attr(out, "status") %||% 0L
  if (status != 0L) {
    cli::cli_abort("DuckDB CLI failed (exit {status}):\n{paste(out, collapse = '\n')}")
  }
  out
}

sql_quote <- function(x) {
  paste0("'", gsub("'", "''", as.character(x)), "'")
}

parse_gtfs_header <- function(txt_path) {
  hdr_line <- readLines(txt_path, n = 1L, warn = FALSE, encoding = "UTF-8")
  if (length(hdr_line) == 0L || !nzchar(hdr_line)) {
    return(character())
  }
  hdr_line <- sub("^\ufeff", "", hdr_line)
  cols <- strsplit(hdr_line, ",", fixed = TRUE)[[1L]]
  trimws(gsub('^"|"$', "", cols))
}

#' Convert a Standard GTFS ZIP Archive to Sorted GTFS-Parquet
#'
#' Extracts GTFS `.txt` CSV files from `gtfs_zip`, converts each table into a
#' sorted, ZSTD-compressed Parquet file using DuckDB, optionally encodes
#' `arrival_time` and `departure_time` (`HH:MM:SS`, including `>= 24:00:00`) as
#' `INT32` seconds since service-day midnight, and writes `gtfs_metadata.json`.
#'
#' @param gtfs_zip Path to a GTFS `.zip` archive.
#' @param dest_dir Output directory for `.parquet` files and
#'   `gtfs_metadata.json`.
#' @param compression Parquet codec (default `"zstd"`).
#' @param compression_level ZSTD compression level (default `15L`).
#' @param integer_times Logical; if `TRUE` (default), converts `arrival_time`
#'   and `departure_time` in `stop_times` into `INT32` `arrival_time_sec` and
#'   `departure_time_sec`.
#' @param overwrite Logical; overwrite existing `gtfs_metadata.json` and
#'   `.parquet` files? Defaults to `FALSE`.
#'
#' @return Invisibly returns the parsed metadata list.
#' @export
uk_gtfs_to_parquet <- function(
  gtfs_zip,
  dest_dir,
  compression = "zstd",
  compression_level = 15L,
  integer_times = TRUE,
  overwrite = FALSE
) {
  if (!fs::file_exists(gtfs_zip)) {
    cli::cli_abort("GTFS ZIP not found: {.path {gtfs_zip}}")
  }
  meta_path <- fs::path(dest_dir, "gtfs_metadata.json")
  if (!isTRUE(overwrite) && fs::file_exists(meta_path)) {
    cli::cli_inform("Skipping existing GTFS-Parquet in {.path {dest_dir}}.")
    return(invisible(jsonlite::read_json(meta_path, simplifyVector = TRUE)))
  }

  fs::dir_create(dest_dir, recurse = TRUE)
  tmp_dir <- fs::path(tempdir(), paste0("uktransit_gtfs_", basename(tempfile())))
  fs::dir_create(tmp_dir, recurse = TRUE)
  on.exit(if (fs::dir_exists(tmp_dir)) fs::dir_delete(tmp_dir), add = TRUE)

  utils::unzip(gtfs_zip, exdir = tmp_dir)
  txt_files <- list.files(tmp_dir, pattern = "\\.txt$", recursive = TRUE, full.names = TRUE)
  if (length(txt_files) == 0L) {
    cli::cli_abort("No .txt GTFS tables found inside {.path {gtfs_zip}}.")
  }

  zip_bytes <- as.numeric(fs::file_size(gtfs_zip))
  csv_bytes <- sum(as.numeric(fs::file_size(txt_files)), na.rm = TRUE)

  sql_lines <- character()
  table_names <- character()
  pq_paths <- character()

  for (tf in txt_files) {
    tbl <- sub("\\.txt$", "", basename(tf), ignore.case = TRUE)
    cols <- parse_gtfs_header(tf)
    if (length(cols) == 0L) next

    pq_file <- as.character(fs::path(dest_dir, paste0(tbl, ".parquet")))
    table_names <- c(table_names, tbl)
    pq_paths <- c(pq_paths, pq_file)

    select_exprs <- character()
    for (col in cols) {
      qcol <- paste0('"', gsub('"', '""', col), '"')
      if (tbl == "stop_times" && isTRUE(integer_times) && col %in% c("arrival_time", "departure_time")) {
        sec_name <- paste0(col, "_sec")
        select_exprs <- c(
          select_exprs,
          sprintf(
            "CASE WHEN %s IS NULL OR trim(%s) = '' THEN NULL ELSE CAST(split_part(trim(%s), ':', 1) AS INTEGER) * 3600 + CAST(split_part(trim(%s), ':', 2) AS INTEGER) * 60 + CAST(split_part(trim(%s), ':', 3) AS INTEGER) END AS %s",
            qcol, qcol, qcol, qcol, qcol, sec_name
          )
        )
      } else if ((tbl == "stop_times" && col == "stop_sequence") || (tbl == "shapes" && col == "shape_pt_sequence")) {
        select_exprs <- c(select_exprs, sprintf("TRY_CAST(NULLIF(trim(%s), '') AS INTEGER) AS %s", qcol, qcol))
      } else if ((tbl == "stops" && col %in% c("stop_lat", "stop_lon")) || (tbl == "shapes" && col %in% c("shape_pt_lat", "shape_pt_lon"))) {
        select_exprs <- c(select_exprs, sprintf("TRY_CAST(NULLIF(trim(%s), '') AS DOUBLE) AS %s", qcol, qcol))
      } else {
        select_exprs <- c(select_exprs, qcol)
      }
    }

    order_clause <- ""
    if (tbl == "stop_times" && all(c("trip_id", "stop_sequence") %in% cols)) {
      order_clause <- " ORDER BY trip_id, stop_sequence"
    } else if (tbl == "shapes" && all(c("shape_id", "shape_pt_sequence") %in% cols)) {
      order_clause <- " ORDER BY shape_id, shape_pt_sequence"
    } else if (tbl == "trips" && all(c("route_id", "service_id", "trip_id") %in% cols)) {
      order_clause <- " ORDER BY route_id, service_id, trip_id"
    } else if (tbl == "stops" && "stop_id" %in% cols) {
      order_clause <- " ORDER BY stop_id"
    }

    sql_lines <- c(
      sql_lines,
      sprintf(
        "COPY (SELECT %s FROM read_csv(%s, delim=',', quote='\"', escape='\"', all_varchar=true, header=true, ignore_errors=false)%s) TO %s (FORMAT PARQUET, COMPRESSION %s, COMPRESSION_LEVEL %d);",
        paste(select_exprs, collapse = ", "),
        sql_quote(tf),
        order_clause,
        sql_quote(pq_file),
        toupper(compression),
        as.integer(compression_level)
      )
    )
  }

  run_duckdb_sql(sql_lines)

  # Collect row counts via DuckDB
  count_sql <- vapply(seq_along(table_names), function(i) {
    sprintf("SELECT '%s' || '|' || CAST(COUNT(*) AS VARCHAR) FROM read_parquet(%s);", table_names[i], sql_quote(pq_paths[i]))
  }, character(1))
  count_out <- run_duckdb_sql(count_sql)
  row_counts <- as.list(rep(0, length(table_names)))
  names(row_counts) <- table_names
  for (ln in count_out) {
    parts <- strsplit(ln, "|", fixed = TRUE)[[1L]]
    if (length(parts) == 2L && parts[1L] %in% names(row_counts)) {
      row_counts[[parts[1L]]] <- as.numeric(parts[2L])
    }
  }

  pq_bytes <- sum(as.numeric(fs::file_size(pq_paths)), na.rm = TRUE)
  meta <- list(
    source_zip = as.character(gtfs_zip),
    created_utc = format(Sys.time(), "%Y-%m-%dT%H:%M:%SZ", tz = "UTC"),
    compression = compression,
    compression_level = as.integer(compression_level),
    integer_times = isTRUE(integer_times),
    zip_size_bytes = zip_bytes,
    csv_size_bytes = csv_bytes,
    parquet_size_bytes = pq_bytes,
    ratio_vs_csv = round(csv_bytes / max(1, pq_bytes), 2),
    ratio_vs_zip = round(zip_bytes / max(1, pq_bytes), 2),
    row_counts = row_counts
  )
  jsonlite::write_json(meta, meta_path, auto_unbox = TRUE, pretty = TRUE)
  cli::cli_inform(
    "Converted {.path {basename(gtfs_zip)}} -> GTFS-Parquet: {round(pq_bytes / 1024^2, 2)} MB ({meta$ratio_vs_csv}x vs CSV, {meta$ratio_vs_zip}x vs ZIP)."
  )
  invisible(meta)
}

#' Reconstruct a Standard GTFS ZIP Archive from GTFS-Parquet
#'
#' Losslessly exports a GTFS-Parquet directory created by
#' `uk_gtfs_to_parquet()` back into standard GTFS `.txt` CSV files (formatting
#' `arrival_time_sec` and `departure_time_sec` back into `HH:MM:SS`) and writes
#' a standard GTFS `.zip` archive.
#'
#' @param parquet_dir Directory containing GTFS `.parquet` files.
#' @param dest_zip Destination `.zip` file path.
#' @param overwrite Logical; overwrite existing `dest_zip`? Defaults to `FALSE`.
#'
#' @return Invisibly returns `dest_zip`.
#' @export
uk_parquet_to_gtfs <- function(parquet_dir, dest_zip, overwrite = FALSE) {
  if (!fs::dir_exists(parquet_dir)) {
    cli::cli_abort("Parquet directory not found: {.path {parquet_dir}}")
  }
  dest_zip <- as.character(dest_zip)
  if (!isTRUE(overwrite) && fs::file_exists(dest_zip)) {
    cli::cli_inform("Skipping existing GTFS ZIP {.path {dest_zip}}.")
    return(invisible(dest_zip))
  }

  pq_files <- list.files(parquet_dir, pattern = "\\.parquet$", full.names = TRUE)
  if (length(pq_files) == 0L) {
    cli::cli_abort("No .parquet files found in {.path {parquet_dir}}.")
  }

  tmp_out <- fs::path(tempdir(), paste0("uktransit_pq2gtfs_", basename(tempfile())))
  fs::dir_create(tmp_out, recurse = TRUE)
  on.exit(if (fs::dir_exists(tmp_out)) fs::dir_delete(tmp_out), add = TRUE)

  sql_lines <- character()
  txt_paths <- character()
  for (pf in pq_files) {
    tbl <- sub("\\.parquet$", "", basename(pf))
    desc_out <- run_duckdb_sql(sprintf(
      "SELECT column_name FROM (DESCRIBE SELECT * FROM read_parquet(%s));",
      sql_quote(pf)
    ))
    cols <- trimws(desc_out)
    select_exprs <- vapply(cols, function(col) {
      if (tbl == "stop_times" && col %in% c("arrival_time_sec", "departure_time_sec")) {
        orig_col <- sub("_sec$", "", col)
        sprintf(
          "CASE WHEN %s IS NULL THEN '' ELSE printf('%%02d:%%02d:%%02d', %s // 3600, (%s %% 3600) // 60, %s %% 60) END AS %s",
          col, col, col, col, orig_col
        )
      } else {
        paste0('"', gsub('"', '""', col), '"')
      }
    }, character(1))

    txt_path <- as.character(fs::path(tmp_out, paste0(tbl, ".txt")))
    txt_paths <- c(txt_paths, txt_path)
    sql_lines <- c(
      sql_lines,
      sprintf(
        "COPY (SELECT %s FROM read_parquet(%s)) TO %s (FORMAT CSV, HEADER true, DELIMITER ',');",
        paste(select_exprs, collapse = ", "),
        sql_quote(pf),
        sql_quote(txt_path)
      )
    )
  }

  run_duckdb_sql(sql_lines)
  fs::dir_create(fs::path_dir(dest_zip), recurse = TRUE)
  if (fs::file_exists(dest_zip)) fs::file_delete(dest_zip)
  utils::zip(zipfile = dest_zip, files = txt_paths, flags = "-jq")
  cli::cli_inform("Reconstructed GTFS ZIP at {.path {dest_zip}}.")
  invisible(dest_zip)
}
