test_that("uk_get_data_directory respects UKTRANSIT_DATA_DIRECTORY and falls back to tempdir()", {
  old <- Sys.getenv("UKTRANSIT_DATA_DIRECTORY", unset = NA_character_)
  on.exit({
    if (is.na(old)) {
      Sys.unsetenv("UKTRANSIT_DATA_DIRECTORY")
    } else {
      Sys.setenv(UKTRANSIT_DATA_DIRECTORY = old)
    }
  }, add = TRUE)

  Sys.unsetenv("UKTRANSIT_DATA_DIRECTORY")
  expect_equal(uk_get_data_directory(), as.character(fs::path_norm(tempdir())))
  expect_equal(
    uk_get_data_directory("naptan"),
    as.character(fs::path(tempdir(), "naptan"))
  )

  tmp_dir <- fs::path(tempdir(), "uktransit_test_dir")
  fs::dir_create(tmp_dir)
  on.exit(fs::dir_delete(tmp_dir), add = TRUE)

  uk_set_data_directory(tmp_dir)
  expect_equal(uk_get_data_directory(), as.character(fs::path_norm(tmp_dir)))
  expect_equal(
    uk_get_data_directory("orr/tables"),
    as.character(fs::path(tmp_dir, "orr/tables"))
  )
})

test_that("uk_set_data_directory errors when missing unless create = TRUE", {
  old <- Sys.getenv("UKTRANSIT_DATA_DIRECTORY", unset = NA_character_)
  on.exit({
    if (is.na(old)) {
      Sys.unsetenv("UKTRANSIT_DATA_DIRECTORY")
    } else {
      Sys.setenv(UKTRANSIT_DATA_DIRECTORY = old)
    }
  }, add = TRUE)

  missing_dir <- fs::path(tempdir(), "does_not_exist_uktransit_xyz")
  if (fs::dir_exists(missing_dir)) fs::dir_delete(missing_dir)
  expect_error(uk_set_data_directory(missing_dir))

  uk_set_data_directory(missing_dir, create = TRUE)
  expect_true(fs::dir_exists(missing_dir))
  fs::dir_delete(missing_dir)
})
