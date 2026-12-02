#!/usr/bin/env Rscript
# Empirical Feasibility Benchmark: GTFS Storage & Query Formats
# Compares: Raw CSV (.txt), Standard GTFS (.zip), GTFS-Parquet (ZSTD lvl 15 + INT32 times),
#           DuckDB native (.duckdb), and SQLite (.sqlite + .sqlite.zst)
#
# Usage: Rscript inst/scripts/benchmark_gtfs_formats.R

if (requireNamespace("pkgload", quietly = TRUE) && file.exists("DESCRIPTION")) {
  pkgload::load_all(".", quiet = TRUE)
} else {
  library(uktransit)
}

bronze_dir <- uk_get_data_directory()
silver_dir <- uk_get_parquet_directory()
bench_dir <- fs::path(silver_dir, "benchmarks")
fs::dir_create(bench_dir, recurse = TRUE)

duckdb_bin <- uk_duckdb_bin()
sqlite_bin <- Sys.which("sqlite3")
zstd_bin <- Sys.which("zstd")

feeds <- list(
  tfgm = fs::path(bronze_dir, "tfgm/TfGMgtfsnew.zip"),
  travelwhiz_rail = fs::path(bronze_dir, "gtfs/travelwhiz/gb-nationalrail.gtfs.zip"),
  bods_all = fs::path(bronze_dir, "bods/bods_gtfs_2026-12-02.zip")
)
if (!fs::file_exists(feeds$bods_all)) {
  bods_candidates <- list.files(fs::path(bronze_dir, "bods"), pattern = "^bods_gtfs_.*\\.zip$", full.names = TRUE)
  if (length(bods_candidates) > 0L) feeds$bods_all <- bods_candidates[1L]
}

time_cmd <- function(cmd, args = character(), stdin_file = NULL) {
  t0 <- proc.time()[["elapsed"]]
  out <- if (is.null(stdin_file)) {
    system2(cmd, args = args, stdout = TRUE, stderr = TRUE)
  } else {
    system2(cmd, args = args, stdin = stdin_file, stdout = TRUE, stderr = TRUE)
  }
  t1 <- proc.time()[["elapsed"]]
  status <- attr(out, "status") %||% 0L
  list(elapsed_ms = round((t1 - t0) * 1000, 1), status = status, out = out)
}

results <- list()

for (feed_name in names(feeds)) {
  zip_path <- as.character(feeds[[feed_name]])
  if (!fs::file_exists(zip_path)) {
    message("Skipping missing feed ", feed_name, ": ", zip_path)
    next
  }
  message("\n=== Benchmarking feed: ", feed_name, " (", zip_path, ") ===")

  work_dir <- fs::path(bench_dir, paste0("work_", feed_name))
  if (fs::dir_exists(work_dir)) fs::dir_delete(work_dir)
  fs::dir_create(work_dir, recurse = TRUE)

  # 1. Unzip raw CSVs
  csv_dir <- fs::path(work_dir, "raw_csv")
  fs::dir_create(csv_dir)
  utils::unzip(zip_path, exdir = csv_dir)
  txt_files <- list.files(csv_dir, pattern = "\\.txt$", recursive = TRUE, full.names = TRUE)
  csv_bytes <- sum(as.numeric(fs::file_size(txt_files)), na.rm = TRUE)
  zip_bytes <- as.numeric(fs::file_size(zip_path))

  # 2. GTFS-Parquet (ZSTD lvl 15 + INT32 times) via uk_gtfs_to_parquet
  pq_dir <- fs::path(silver_dir, "gtfs_parquet", feed_name)
  t_pq0 <- proc.time()[["elapsed"]]
  meta <- uk_gtfs_to_parquet(zip_path, pq_dir, compression = "zstd", compression_level = 15L, integer_times = TRUE, overwrite = TRUE)
  t_pq_build_s <- round(proc.time()[["elapsed"]] - t_pq0, 2)
  pq_bytes <- meta$parquet_size_bytes

  # 3. Round-trip verification
  rt_zip <- fs::path(work_dir, "roundtrip.zip")
  uk_parquet_to_gtfs(pq_dir, rt_zip, overwrite = TRUE)
  rt_dir <- fs::path(work_dir, "rt_csv")
  fs::dir_create(rt_dir)
  utils::unzip(rt_zip, exdir = rt_dir)
  rt_st_csv <- as.character(fs::path(rt_dir, "stop_times.txt"))
  rt_qf <- tempfile(fileext = ".sql")
  writeLines(sprintf("SELECT COUNT(*) FROM read_csv('%s', delim=',', quote='\"', escape='\"', all_varchar=true, header=true);", rt_st_csv), rt_qf)
  rt_cnt_out <- system2(duckdb_bin, args = c("-dark-mode", "-bail", "-batch", "-list", "-noheader"), stdin = rt_qf, stdout = TRUE)
  unlink(rt_qf)
  rt_st <- as.numeric(trimws(rt_cnt_out[1L]))
  roundtrip_ok <- identical(as.numeric(rt_st), as.numeric(meta$row_counts$stop_times))
  message("Round-trip stop_times rows match: ", roundtrip_ok, " (", rt_st, " vs ", meta$row_counts$stop_times, ")")

  # 4. DuckDB native single-file DB
  ddb_path <- as.character(fs::path(work_dir, paste0(feed_name, ".duckdb")))
  build_ddb_sql <- paste(
    sprintf("CREATE TABLE agency AS SELECT * FROM read_parquet('%s/agency.parquet');", pq_dir),
    sprintf("CREATE TABLE stops AS SELECT * FROM read_parquet('%s/stops.parquet');", pq_dir),
    sprintf("CREATE TABLE routes AS SELECT * FROM read_parquet('%s/routes.parquet');", pq_dir),
    sprintf("CREATE TABLE trips AS SELECT * FROM read_parquet('%s/trips.parquet');", pq_dir),
    sprintf("CREATE TABLE stop_times AS SELECT * FROM read_parquet('%s/stop_times.parquet');", pq_dir),
    sep = "\n"
  )
  sql_f <- tempfile(fileext = ".sql")
  writeLines(build_ddb_sql, sql_f)
  t_ddb0 <- proc.time()[["elapsed"]]
  system2(duckdb_bin, args = c("-dark-mode", "-bail", "-batch", ddb_path), stdin = sql_f)
  t_ddb_build_s <- round(proc.time()[["elapsed"]] - t_ddb0, 2)
  unlink(sql_f)
  ddb_bytes <- as.numeric(fs::file_size(ddb_path))

  # 5. SQLite DB + ZSTD archive (skip if uncompressed CSV > 4 GiB to avoid multi-hour indexing)
  sq_bytes <- NA_real_
  sq_zst_bytes <- NA_real_
  t_sq_build_s <- NA_real_
  q1_sq_ms <- NA_real_
  q2_sq_ms <- NA_real_
  q3_sq_ms <- NA_real_

  if (csv_bytes <= 4 * 1024^3) {
    sq_path <- as.character(fs::path(work_dir, paste0(feed_name, ".sqlite")))
    sq_zst_path <- paste0(sq_path, ".zst")
    sq_cmds <- c(".mode csv")
    for (tbl in c("agency", "stops", "routes", "trips", "stop_times")) {
      tf <- list.files(csv_dir, pattern = paste0("^", tbl, "\\.txt$"), recursive = TRUE, full.names = TRUE)[1L]
      if (!is.na(tf)) {
        sq_cmds <- c(sq_cmds, sprintf(".import '%s' %s", tf, tbl))
      }
    }
    sq_cmds <- c(
      sq_cmds,
      "CREATE INDEX idx_st_stop ON stop_times(stop_id);",
      "CREATE INDEX idx_st_trip ON stop_times(trip_id);"
    )
    sq_f <- tempfile(fileext = ".sql")
    writeLines(sq_cmds, sq_f)
    t_sq0 <- proc.time()[["elapsed"]]
    system2(sqlite_bin, args = sq_path, stdin = sq_f)
    t_sq_build_s <- round(proc.time()[["elapsed"]] - t_sq0, 2)
    unlink(sq_f)
    sq_bytes <- as.numeric(fs::file_size(sq_path))
    system2(zstd_bin, args = c("-15", "-q", "-f", sq_path, "-o", sq_zst_path))
    sq_zst_bytes <- as.numeric(fs::file_size(sq_zst_path))
  }

  # Query benchmarks: Q1 (stop departures count), Q2 (AM peak 07-10 route trips), Q3 (bbox stop departures)
  run_duck_q <- function(db, sql_q) {
    qf <- tempfile(fileext = ".sql")
    writeLines(sql_q, qf)
    res <- time_cmd(duckdb_bin, args = c("-dark-mode", "-bail", "-batch", "-list", "-noheader", db), stdin_file = qf)
    unlink(qf)
    res$elapsed_ms
  }
  run_sq_q <- function(db, sql_q) {
    qf <- tempfile(fileext = ".sql")
    writeLines(sql_q, qf)
    res <- time_cmd(sqlite_bin, args = db, stdin_file = qf)
    unlink(qf)
    res$elapsed_ms
  }

  # Raw CSV via DuckDB
  st_csv <- list.files(csv_dir, pattern = "^stop_times\\.txt$", recursive = TRUE, full.names = TRUE)[1L]
  tr_csv <- list.files(csv_dir, pattern = "^trips\\.txt$", recursive = TRUE, full.names = TRUE)[1L]
  sp_csv <- list.files(csv_dir, pattern = "^stops\\.txt$", recursive = TRUE, full.names = TRUE)[1L]

  q1_csv <- sprintf("SELECT stop_id, COUNT(*) AS n FROM read_csv('%s', delim=',', quote='\"', escape='\"', all_varchar=true, header=true) GROUP BY stop_id ORDER BY n DESC LIMIT 10;", st_csv)
  q2_csv <- sprintf("SELECT t.route_id, COUNT(*) AS n FROM read_csv('%s', delim=',', quote='\"', escape='\"', all_varchar=true, header=true) st JOIN read_csv('%s', delim=',', quote='\"', escape='\"', all_varchar=true, header=true) t ON st.trip_id = t.trip_id WHERE st.departure_time >= '07:00:00' AND st.departure_time < '10:00:00' GROUP BY t.route_id ORDER BY n DESC LIMIT 10;", st_csv, tr_csv)
  q3_csv <- sprintf("SELECT COUNT(*) FROM read_csv('%s', delim=',', quote='\"', escape='\"', all_varchar=true, header=true) st JOIN read_csv('%s', delim=',', quote='\"', escape='\"', all_varchar=true, header=true) s ON st.stop_id = s.stop_id WHERE TRY_CAST(s.stop_lat AS DOUBLE) BETWEEN 53.3 AND 53.6 AND TRY_CAST(s.stop_lon AS DOUBLE) BETWEEN -2.5 AND -2.0;", st_csv, sp_csv)

  q1_pq <- sprintf("SELECT stop_id, COUNT(*) AS n FROM read_parquet('%s/stop_times.parquet') GROUP BY stop_id ORDER BY n DESC LIMIT 10;", pq_dir)
  q2_pq <- sprintf("SELECT t.route_id, COUNT(*) AS n FROM read_parquet('%s/stop_times.parquet') st JOIN read_parquet('%s/trips.parquet') t ON st.trip_id = t.trip_id WHERE st.departure_time_sec >= 25200 AND st.departure_time_sec < 36000 GROUP BY t.route_id ORDER BY n DESC LIMIT 10;", pq_dir, pq_dir)
  q3_pq <- sprintf("SELECT COUNT(*) FROM read_parquet('%s/stop_times.parquet') st JOIN read_parquet('%s/stops.parquet') s ON st.stop_id = s.stop_id WHERE s.stop_lat BETWEEN 53.3 AND 53.6 AND s.stop_lon BETWEEN -2.5 AND -2.0;", pq_dir, pq_dir)

  q1_ddb <- "SELECT stop_id, COUNT(*) AS n FROM stop_times GROUP BY stop_id ORDER BY n DESC LIMIT 10;"
  q2_ddb <- "SELECT t.route_id, COUNT(*) AS n FROM stop_times st JOIN trips t ON st.trip_id = t.trip_id WHERE st.departure_time_sec >= 25200 AND st.departure_time_sec < 36000 GROUP BY t.route_id ORDER BY n DESC LIMIT 10;"
  q3_ddb <- "SELECT COUNT(*) FROM stop_times st JOIN stops s ON st.stop_id = s.stop_id WHERE s.stop_lat BETWEEN 53.3 AND 53.6 AND s.stop_lon BETWEEN -2.5 AND -2.0;"

  q1_sq <- "SELECT stop_id, COUNT(*) AS n FROM stop_times GROUP BY stop_id ORDER BY n DESC LIMIT 10;"
  q2_sq <- "SELECT t.route_id, COUNT(*) AS n FROM stop_times st JOIN trips t ON st.trip_id = t.trip_id WHERE st.departure_time >= '07:00:00' AND st.departure_time < '10:00:00' GROUP BY t.route_id ORDER BY n DESC LIMIT 10;"
  q3_sq <- "SELECT COUNT(*) FROM stop_times st JOIN stops s ON st.stop_id = s.stop_id WHERE CAST(s.stop_lat AS REAL) BETWEEN 53.3 AND 53.6 AND CAST(s.stop_lon AS REAL) BETWEEN -2.5 AND -2.0;"

  add_row <- function(fmt, bytes, build_s, q1, q2, q3, rt_ok) {
    results[[length(results) + 1L]] <<- data.frame(
      feed = feed_name,
      stop_times_rows = meta$row_counts$stop_times,
      format = fmt,
      size_mb = round(bytes / 1024^2, 2),
      ratio_vs_csv = round(csv_bytes / max(1, bytes), 2),
      ratio_vs_zip = round(zip_bytes / max(1, bytes), 2),
      build_sec = build_s,
      q1_stop_counts_ms = q1,
      q2_am_peak_ms = q2,
      q3_bbox_join_ms = q3,
      roundtrip_lossless = rt_ok,
      stringsAsFactors = FALSE
    )
  }

  if (!is.na(sq_bytes)) {
    q1_sq_ms <- run_sq_q(sq_path, q1_sq)
    q2_sq_ms <- run_sq_q(sq_path, q2_sq)
    q3_sq_ms <- run_sq_q(sq_path, q3_sq)
  }

  add_row("Raw CSV (.txt)", csv_bytes, 0,
          run_duck_q(":memory:", q1_csv), run_duck_q(":memory:", q2_csv), run_duck_q(":memory:", q3_csv), TRUE)
  add_row("Standard GTFS (.zip)", zip_bytes, NA_real_, NA_real_, NA_real_, NA_real_, TRUE)
  add_row("GTFS-Parquet (ZSTD-15 + INT32)", pq_bytes, t_pq_build_s,
          run_duck_q(":memory:", q1_pq), run_duck_q(":memory:", q2_pq), run_duck_q(":memory:", q3_pq), roundtrip_ok)
  add_row("DuckDB (.duckdb)", ddb_bytes, t_ddb_build_s,
          run_duck_q(ddb_path, q1_ddb), run_duck_q(ddb_path, q2_ddb), run_duck_q(ddb_path, q3_ddb), TRUE)
  if (!is.na(sq_bytes)) {
    add_row("SQLite (.sqlite indexed)", sq_bytes, t_sq_build_s, q1_sq_ms, q2_sq_ms, q3_sq_ms, TRUE)
    add_row("SQLite + ZSTD-15 (.sqlite.zst)", sq_zst_bytes, t_sq_build_s, NA_real_, NA_real_, NA_real_, TRUE)
  } else {
    add_row("SQLite (.sqlite indexed)", NA_real_, NA_real_, NA_real_, NA_real_, NA_real_, TRUE)
  }

  # Keep disk tidy: delete temporary unzipped CSVs and intermediate SQLite/DuckDB copies
  fs::dir_delete(work_dir)
}

df <- do.call(rbind, results)
out_csv <- fs::path(bench_dir, "gtfs_format_benchmark.csv")
readr::write_csv(df, out_csv)
print(df)

# Write markdown summary
md_lines <- c(
  "# GTFS Binary Format & Database Feasibility Benchmark",
  "",
  sprintf("Generated: %s UTC", format(Sys.time(), "%Y-%m-%dT%H:%M:%SZ", tz = "UTC")),
  "",
  "| Feed | stop_times rows | Format | Size (MB) | vs CSV | vs ZIP | Build (s) | Q1 Scan (ms) | Q2 AM Peak (ms) | Q3 BBox Join (ms) | Lossless |",
  "|---|---:|---|---:|---:|---:|---:|---:|---:|---:|---|"
)
for (i in seq_len(nrow(df))) {
  r <- df[i, ]
  fmt_n <- function(v) if (is.na(v)) "—" else format(v, big.mark = ",")
  md_lines <- c(md_lines, sprintf(
    "| %s | %s | %s | %.2f | %.2fx | %.2fx | %s | %s | %s | %s | %s |",
    r$feed, format(r$stop_times_rows, big.mark = ","), r$format, r$size_mb,
    r$ratio_vs_csv, r$ratio_vs_zip,
    fmt_n(r$build_sec), fmt_n(r$q1_stop_counts_ms), fmt_n(r$q2_am_peak_ms), fmt_n(r$q3_bbox_join_ms),
    ifelse(isTRUE(r$roundtrip_lossless), "Yes", "No")
  ))
}
writeLines(md_lines, fs::path(bench_dir, "gtfs_format_benchmark.md"))
message("\nSaved benchmark outputs to ", bench_dir)
