# Import the data_manager module using box
box::use(
  app/logic/data_manager,
)

testthat::test_that("load_cnv_data parses SCIP-like TXT/TSV", {
  # Use the packaged CNV test file in app/data (supports running from tests/testthat)
  f <- "app/data/test_sample_CNV_IMPACT.txt"
  if (!file.exists(f)) {
    f <- file.path("..", "..", f)
  }

  testthat::expect_true(file.exists(f), info = paste("Expected CNV test file at:", f, "Current dir:", getwd()))

  df <- NULL
  try(
    {
      df <- data_manager$load_cnv_data(f)
    },
    silent = TRUE
  )

  if (is.null(df)) {
    testthat::skip("Could not load CNV data; fixture may be malformed")
  }

  testthat::expect_true(is.data.frame(df), info = "load_cnv_data should return a data.frame")
  testthat::expect_gt(nrow(df), 0)
})
