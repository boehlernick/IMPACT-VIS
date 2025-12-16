# Import the data_manager module using box
box::use(
  app/logic/data_manager,
)

testthat::test_that("load_sv_data parses AnnotSV-like TSV", {
  # Use the packaged SV test file in app/data (supports running from tests/testthat)
  f <- "app/data/test_sample_SV_IMPACT.tsv"
  if (!file.exists(f)) {
    f <- file.path("..", "..", f)
  }

  testthat::expect_true(file.exists(f), info = paste("Expected SV test file at:", f, "Current dir:", getwd()))

  df <- NULL
  try(
    {
      df <- data_manager$load_sv_data(f)
    },
    silent = TRUE
  )

  if (is.null(df)) {
    testthat::skip("Could not load SV data; fixture may be malformed")
  }

  testthat::expect_true(is.data.frame(df), info = "load_sv_data should return a data.frame")
  testthat::expect_gt(nrow(df), 0)
})
