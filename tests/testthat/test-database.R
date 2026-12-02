test_that("uk_get_parquet_directory respects UKTRANSIT_PARQUET_DIRECTORY", {
  old_p <- Sys.getenv("UKTRANSIT_PARQUET_DIRECTORY", unset = NA_character_)
  old_d <- Sys.getenv("UKTRANSIT_DATA_DIRECTORY", unset = NA_character_)
  on.exit({
    if (is.na(old_p)) Sys.unsetenv("UKTRANSIT_PARQUET_DIRECTORY") else Sys.setenv(UKTRANSIT_PARQUET_DIRECTORY = old_p)
    if (is.na(old_d)) Sys.unsetenv("UKTRANSIT_DATA_DIRECTORY") else Sys.setenv(UKTRANSIT_DATA_DIRECTORY = old_d)
  }, add = TRUE)

  Sys.unsetenv("UKTRANSIT_PARQUET_DIRECTORY")
  Sys.setenv(UKTRANSIT_DATA_DIRECTORY = "/tmp")
  expect_equal(uk_get_parquet_directory(), "/tmp/parquet")
  expect_equal(uk_get_parquet_directory("publication"), "/tmp/parquet/publication")

  tmp_pq <- fs::path(tempdir(), "uktransit_pq_test")
  on.exit(if (fs::dir_exists(tmp_pq)) fs::dir_delete(tmp_pq), add = TRUE)
  uk_set_parquet_directory(tmp_pq, create = TRUE)
  expect_equal(uk_get_parquet_directory(), as.character(fs::path_norm(tmp_pq)))
})

test_that("uk_gtfs_to_parquet and uk_parquet_to_gtfs perform lossless round-trip including >=24:00 times", {
  skip_if(inherits(try(uk_duckdb_bin(), silent = TRUE), "try-error"), "duckdb CLI not available")

  work <- fs::path(tempdir(), paste0("gtfs_rt_", basename(tempfile())))
  fs::dir_create(work)
  on.exit(if (fs::dir_exists(work)) fs::dir_delete(work), add = TRUE)

  src_txt <- fs::path(work, "src")
  fs::dir_create(src_txt)
  writeLines(c("agency_id,agency_name,agency_url,agency_timezone", "OP1,Test Bus,https://example.org,Europe/London"), fs::path(src_txt, "agency.txt"))
  writeLines(c("stop_id,stop_name,stop_lat,stop_lon", "S1,Stop One,53.8008,-1.5491", "S2,Stop Two,53.8100,-1.5500"), fs::path(src_txt, "stops.txt"))
  writeLines(c("route_id,agency_id,route_short_name,route_type", "R1,OP1,10,3"), fs::path(src_txt, "routes.txt"))
  writeLines(c("route_id,service_id,trip_id", "R1,WD,T1"), fs::path(src_txt, "trips.txt"))
  writeLines(c(
    "trip_id,arrival_time,departure_time,stop_id,stop_sequence",
    "T1,08:05:00,08:05:00,S1,1",
    "T1,25:10:00,25:12:00,S2,2"
  ), fs::path(src_txt, "stop_times.txt"))

  src_zip <- as.character(fs::path(work, "test_gtfs.zip"))
  utils::zip(src_zip, files = list.files(src_txt, full.names = TRUE), flags = "-jq")

  pq_dir <- fs::path(work, "pq")
  meta <- uk_gtfs_to_parquet(src_zip, pq_dir)
  expect_true(fs::file_exists(fs::path(pq_dir, "gtfs_metadata.json")))
  expect_equal(meta$row_counts$stop_times, 2)

  rt_zip <- as.character(fs::path(work, "roundtrip_gtfs.zip"))
  uk_parquet_to_gtfs(pq_dir, rt_zip)
  expect_true(fs::file_exists(rt_zip))

  rt_txt <- fs::path(work, "rt_out")
  utils::unzip(rt_zip, exdir = rt_txt)
  st <- readr::read_csv(fs::path(rt_txt, "stop_times.txt"), col_types = readr::cols(.default = "c"), show_col_types = FALSE)
  expect_equal(nrow(st), 2L)
  expect_equal(st$arrival_time, c("08:05:00", "25:10:00"))
  expect_equal(st$departure_time, c("08:05:00", "25:12:00"))
})
