test_that("uk_dft_slugs and uk_bods_gtfs_regions return expected entries", {
  slugs <- uk_dft_slugs()
  expect_true(is.character(slugs))
  expect_true(all(c("bus", "lrt", "tsgb_modal", "spas", "connectivity", "nts03") %in% names(slugs)))

  regions <- uk_bods_gtfs_regions()
  expect_true(all(c("all", "yorkshire", "london", "wales", "scotland") %in% regions))
})

test_that("parse_ukgwa_timemap extracts timestamps and injects id_ modifier", {
  sample_timemap <- paste(
    '<http://naptan.app.dft.gov.uk/DataRequest/Naptan.ashx>; rel="original",',
    '<https://webarchive.nationalarchives.gov.uk/ukgwa/20160401120000/http://naptan.app.dft.gov.uk/DataRequest/Naptan.ashx>; rel="first memento"; datetime="Fri, 01 Apr 2016 12:00:00 GMT",',
    '<https://webarchive.nationalarchives.gov.uk/ukgwa/20210305103000/http://naptan.app.dft.gov.uk/DataRequest/Naptan.ashx>; rel="last memento"; datetime="Fri, 05 Mar 2021 10:30:00 GMT"'
  )
  df <- uktransit:::parse_ukgwa_timemap(sample_timemap)
  expect_equal(nrow(df), 2L)
  expect_equal(df$timestamp, c("20160401120000", "20210305103000"))
  expect_equal(
    df$raw_url[1L],
    "https://webarchive.nationalarchives.gov.uk/ukgwa/20160401120000id_/http://naptan.app.dft.gov.uk/DataRequest/Naptan.ashx"
  )
})

test_that("parse_tfl_s3_xml parses keys including trailing spaces and builds encoded URLs", {
  sample_xml <- '<?xml version="1.0" encoding="UTF-8"?>
<ListBucketResult xmlns="http://s3.amazonaws.com/doc/2006-03-01/">
  <Name>crowding.data.tfl.gov.uk</Name>
  <IsTruncated>false</IsTruncated>
  <Contents>
    <Key>Network Demand/</Key>
    <LastModified>2026-01-01T00:00:00.000Z</LastModified>
    <Size>0</Size>
  </Contents>
  <Contents>
    <Key>Network Demand/Journeys_2025_2026 .csv</Key>
    <LastModified>2026-11-01T00:00:00.000Z</LastModified>
    <Size>15432</Size>
  </Contents>
</ListBucketResult>'

  res <- uktransit:::parse_tfl_s3_xml(sample_xml, bucket = "crowding")
  expect_false(res$is_truncated)
  expect_equal(nrow(res$items), 1L)
  expect_equal(res$items$key[1L], "Network Demand/Journeys_2025_2026 .csv")
  expect_equal(
    res$items$url[1L],
    "https://crowding.data.tfl.gov.uk/Network%20Demand/Journeys_2025_2026%20.csv"
  )
})

test_that("parse_orr_sitemap_html extracts table IDs and page URLs", {
  sample_html <- '<html><body>
    <a href="/about">About</a>
    <a href="/statistics/usage/estimates-of-station-usage/table-1415-time-series">Table 1415: Time series</a>
    <a href="/statistics/performance/punctuality/table-3130a-station-punctuality">Table 3130a</a>
  </body></html>'

  df <- uktransit:::parse_orr_sitemap_html(sample_html)
  expect_equal(nrow(df), 2L)
  expect_equal(df$table_id, c("1415", "3130a"))
  expect_equal(
    df$page_url[1L],
    "https://dataportal.orr.gov.uk/statistics/usage/estimates-of-station-usage/table-1415-time-series"
  )
})

test_that("parse_orr_api_metadata parses columnNames and dataRows", {
  parsed <- list(
    columnNames = list("theme", "table", "api_table_name", "description", "row_count", "last_updated"),
    dataRows = list(
      list("performance", "3114a", "performance__3114a", "PPM", NULL, NULL),
      list("usage", "1214", "usage__1214", "Revenue", NULL, NULL)
    )
  )
  df <- uktransit:::parse_orr_api_metadata(parsed)
  expect_equal(nrow(df), 2L)
  expect_equal(df$theme, c("performance", "usage"))
  expect_equal(df$table, c("3114a", "1214"))
})

test_that("uk_manifest_log appends valid TSV rows and uk_disk_usage_gb sums file sizes", {
  tmp_dir <- fs::path(tempdir(), "uktransit_manifest_test")
  if (fs::dir_exists(tmp_dir)) fs::dir_delete(tmp_dir)
  fs::dir_create(tmp_dir)
  on.exit(fs::dir_delete(tmp_dir), add = TRUE)

  f <- fs::path(tmp_dir, "sample.txt")
  writeLines("hello uktransit", f)

  mpath <- uk_manifest_log("test", "sample", "https://example.com/a", f, data_dir = tmp_dir)
  expect_true(fs::file_exists(mpath))
  lines <- readLines(mpath)
  expect_equal(length(lines), 2L)
  expect_true(grepl("^timestamp_utc\tsource\tdataset", lines[1L]))
  expect_true(grepl("\ttest\tsample\tok\t", lines[2L]))
  expect_gte(uk_disk_usage_gb(tmp_dir), 0)
})
