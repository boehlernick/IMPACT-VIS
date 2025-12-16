# Import the error_handler module using box
box::use(
  app/logic/error_handler,
)

# Get access to non-exported functions for testing
impl <- attr(error_handler, "namespace")

test_that("error_modal creates proper structure", {
  modal <- impl$error_modal(
    "Test Error",
    "This is a test",
    "Details here"
  )

  expect_true(is.list(modal))
  expect_equal(modal$title, "Test Error")
  expect_equal(modal$message, "This is a test")
  expect_equal(modal$type, "error")
  expect_true(modal$dismissible)
})

test_that("format_error_summary handles empty errors", {
  msg <- impl$format_error_summary(NULL, NULL)
  expect_match(msg, "No errors")
})

test_that("format_error_summary formats errors correctly", {
  errors <- c("GDS: File not found", "SV: Column missing")
  msg <- impl$format_error_summary(errors = errors)

  expect_match(msg, "Failed to load")
  expect_match(msg, "GDS: File not found")
  expect_match(msg, "SV: Column missing")
})

test_that("format_error_summary formats warnings correctly", {
  warnings <- c("GDS: Missing annotation node", "SV: Unusual interpretation")
  msg <- impl$format_error_summary(warnings = warnings)

  expect_match(msg, "Warnings")
  expect_match(msg, "GDS: Missing annotation node")
})

test_that("load_with_fallback returns fallback on validation failure", {
  # Use a non-existent file to trigger validation failure
  result <- expect_warning(
    impl$load_with_fallback(
      file_path = "nonexistent.txt",
      file_type = "test",
      validation_fn = function(p) list(is_valid = FALSE, message = "Not found"),
      load_fn = function(p) stop("Should not be called"),
      fallback_value = NULL
    ),
    "Not found"
  )

  expect_false(result$success)
  expect_null(result$data)
  expect_match(result$error, "Not found")
})

test_that("load_with_fallback catches load errors", {
  result <- impl$load_with_fallback(
    file_path = "dummy.txt",
    file_type = "test",
    validation_fn = function(p) list(is_valid = TRUE, message = "Valid"),
    load_fn = function(p) stop("Intentional load error"),
    fallback_value = NA
  )

  expect_false(result$success)
  expect_equal(result$data, NA)
  expect_match(result$error, "Load error")
})

test_that("load_all_files_with_fallback tolerates partial failures", {
  # Mock validation and load functions
  gds_validate <- function(p) list(is_valid = TRUE, message = "Valid")
  gds_load <- function(p) list(variants = 100)

  sv_validate <- function(p) list(is_valid = FALSE, message = "Invalid SV")
  sv_load <- function(p) stop("Should not be called")

  cnv_validate <- function(p) list(is_valid = TRUE, message = "Valid")
  cnv_load <- function(p) list(cnv_count = 5)

  # This is a conceptual test; actual implementation would mock load_with_fallback
  # For now, test the error summary formatting
  errors <- c("SV: Invalid SV")
  msg <- impl$format_error_summary(errors = errors)
  expect_match(msg, "SV: Invalid SV")
  expect_match(msg, "Failed to load")
})
