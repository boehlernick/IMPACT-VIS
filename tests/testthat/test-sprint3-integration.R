#' Integration tests for Sprint 3 validation framework
#' Tests that validators, error handlers, and data loaders work together gracefully

# Source helper functions from fixtures
# (Validators and error handlers are imported via app/logic modules)

test_that("format_error_summary works for mixed errors and warnings", {
  errors <- c("GDS: File not found", "SV: Missing column")
  warnings <- c("CNV: Non-standard interpretation")

  msg <- format_error_summary(errors = errors, warnings = warnings)
  expect_match(msg, "Failed to load")
  expect_match(msg, "GDS: File not found")
  expect_match(msg, "Warnings")
  expect_match(msg, "Non-standard")
})

test_that("format_error_summary handles empty input", {
  msg <- format_error_summary()
  expect_match(msg, "No errors")
})

test_that("CNV validation enforces 6-column format", {
  temp_dir <- tempdir()
  bad_cnv <- file.path(temp_dir, "bad_cnv.txt")

  # Write lines with wrong column count
  writeLines(c(
    "col1\tcol2\tcol3",
    "col1\tcol2\tcol3\tcol4"
  ), bad_cnv)

  validation <- validate_cnv_txt(bad_cnv)
  expect_false(validation$is_valid)
  expect_match(validation$message, "6|column|format")

  unlink(bad_cnv)
})

test_that("CNV validation accepts valid 6-column format", {
  temp_dir <- tempdir()
  good_cnv <- file.path(temp_dir, "good_cnv.txt")

  # Write valid 6-column CNV file
  writeLines(c(
    "cnv_id_1\tsample_id.chr1.100.200.DEL\tPassed\tNote1\t2025-01-01 10:00:00\tuser1",
    "cnv_id_2\tsample_id.chr2.300.400.DUP\tFailed\tNote2\t2025-01-02 10:00:00\tuser2"
  ), good_cnv)

  validation <- validate_cnv_txt(good_cnv)
  expect_true(validation$is_valid)

  unlink(good_cnv)
})

test_that("Error modal structure is well-formed", {
  modal <- error_modal(
    "Test Error",
    "This is a test message",
    "Detailed error information"
  )

  expect_equal(modal$title, "Test Error")
  expect_equal(modal$type, "error")
  expect_true(modal$dismissible)
  expect_equal(modal$message, "This is a test message")
})
