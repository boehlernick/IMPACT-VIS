testthat::test_that("load_cnv_data parses SCIP-like TXT/TSV", {
  if (file.exists("app/logic/data_manager.R")) source("app/logic/data_manager.R")

  f <- file.path("tests", "testthat", "fixtures", "sample_cnv.txt")
  testthat::expect_true(file.exists(f))

  df <- NULL
  try(
    {
      df <- load_cnv_data(f)
    },
    silent = TRUE
  )

  testthat::expect_true(is.data.frame(df), info = "load_cnv_data should return a data.frame")
  testthat::expect_gt(nrow(df), 0)
})
