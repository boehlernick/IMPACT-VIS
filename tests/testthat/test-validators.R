if (file.exists("app/logic/validators.R")) {
  source("app/logic/validators.R")
} else if (file.exists("../../app/logic/validators.R")) {
  # If running from tests/testthat directory
  source("../../app/logic/validators.R")
}

test_that("validate_gds_file handles missing file", {
  result <- validate_gds_file("nonexistent.gds")
  expect_false(result$is_valid)
  expect_match(result$message, "not found")
})

test_that("validate_gds_file handles unreadable file", {
  skip_on_ci()
  skip_on_os("windows") # Permission handling differs on Windows

  # Create a temporary unreadable file
  temp_file <- tempfile(fileext = ".gds")
  file.create(temp_file)
  Sys.chmod(temp_file, mode = "0000")
  on.exit(tryCatch(file.remove(temp_file), error = function(e) NULL))

  result <- validate_gds_file(temp_file)
  expect_false(result$is_valid)
})

test_that("validate_gds_file reports SeqArray missing gracefully", {
  skip_if(requireNamespace("SeqArray", quietly = TRUE), "SeqArray is installed")

  # Mock a scenario where SeqArray is not available
  # (In practice, SeqArray should be installed for this project)
  result <- validate_gds_file("any.gds")
  # Should either fail or report SeqArray missing
  expect_true(!result$is_valid || grepl("SeqArray", result$message, ignore.case = TRUE))
})
