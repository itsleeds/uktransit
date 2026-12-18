test_that("tfwm_feed_urls registers TfWM API portal feeds with exact URLs", {
  expected <- c(
    gtfs = "http://api.tfwm.org.uk/gtfs/tfwm_gtfs.zip",
    trip_updates = "http://api.tfwm.org.uk/gtfs/trip_updates"
  )
  expect_identical(uktransit:::tfwm_feed_urls(), expected)
})

test_that("uk_tfwm_download feed choices match the registry", {
  feed_choices <- eval(formals(uk_tfwm_download)$feeds)
  expect_identical(feed_choices, names(uktransit:::tfwm_feed_urls()))
  expect_error(uk_tfwm_download("nope"), regexp = "should be one of")
})

test_that("uk_tfwm_download errors when TfWM credentials are missing", {
  old_id <- Sys.getenv("TFWM_APP_ID", unset = NA_character_)
  old_key <- Sys.getenv("TFWM_APP_KEY", unset = NA_character_)
  on.exit({
    if (is.na(old_id)) {
      Sys.unsetenv("TFWM_APP_ID")
    } else {
      Sys.setenv(TFWM_APP_ID = old_id)
    }
    if (is.na(old_key)) {
      Sys.unsetenv("TFWM_APP_KEY")
    } else {
      Sys.setenv(TFWM_APP_KEY = old_key)
    }
  }, add = TRUE)

  Sys.unsetenv("TFWM_APP_ID")
  Sys.unsetenv("TFWM_APP_KEY")
  expect_error(uk_tfwm_download("gtfs"), regexp = "Missing TfWM")
})

test_that("tfwm_feed_url appends credentials as percent-encoded query parameters", {
  expect_identical(
    uktransit:::tfwm_feed_url("gtfs", "app123", "key456"),
    "http://api.tfwm.org.uk/gtfs/tfwm_gtfs.zip?app_id=app123&app_key=key456"
  )
  expect_identical(
    uktransit:::tfwm_feed_url("trip_updates", "a b", "k&x=y"),
    "http://api.tfwm.org.uk/gtfs/trip_updates?app_id=a%20b&app_key=k%26x%3Dy"
  )
})