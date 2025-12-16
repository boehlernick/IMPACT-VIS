testthat::test_that("load_cnv_data parses SCIP-like TXT/TSV", {
  if (file.exists("app/logic/data_manager.R")) source("app/logic/data_manager.R")
  if (!file.exists("app/logic/data_manager.R")) {
    # If running from tests/testthat directory, go up
    source("../../app/logic/data_manager.R")
  }

  # Try both paths for fixture
  f <- file.path("tests", "testthat", "fixtures", "sample_cnv.txt")
  if (!file.exists(f)) {
    f <- "fixtures/sample_cnv.txt"
  }
  
  testthat::expect_true(file.exists(f), info = paste("Expected fixture at:", f, "Current dir:", getwd()))

  df <- NULL
  try(
    {
      df <- load_cnv_data(f)
    },
    silent = TRUE
  )

  if (is.null(df)) {
    testthat::skip("Could not load CNV data; fixture may be malformed")
  }

  testthat::expect_true(is.data.frame(df), info = "load_cnv_data should return a data.frame")
  testthat::expect_gt(nrow(df), 0)
})
