test_that("bods_bulk_urls registers all public BODS bulk feeds with exact URLs", {
  expected <- c(
    gtfs = "https://data.bus-data.dft.gov.uk/timetable/download/gtfs-file/all/",
    timetables_txc = "https://data.bus-data.dft.gov.uk/timetable/download/bulk_archive",
    fares = "https://data.bus-data.dft.gov.uk/fares/download/bulk_archive",
    disruptions = "https://data.bus-data.dft.gov.uk/disruptions/download/bulk_archive",
    avl_sirivm = "https://data.bus-data.dft.gov.uk/avl/download/bulk_archive",
    avl_gtfsrt = "https://data.bus-data.dft.gov.uk/avl/download/gtfsrt",
    coach_txc = "https://coach.bus-data.dft.gov.uk/TxC-2.4.zip",
    coach_atco_cif = "https://coach.bus-data.dft.gov.uk/ATCO-CIF.zip",
    data_catalogue = "https://data.bus-data.dft.gov.uk/catalogue/"
  )
  expect_identical(uktransit:::bods_bulk_urls(), expected)
})

test_that("uk_bods_download_bulk feed choices match the registry", {
  feed_choices <- eval(formals(uk_bods_download_bulk)$feed)
  expect_identical(feed_choices, names(uktransit:::bods_bulk_urls()))
  expect_error(uk_bods_download_bulk("coach_gtfs"), regexp = "should be one of")
})