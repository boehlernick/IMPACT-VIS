testthat::test_that("load_sv_data parses AnnotSV-like TSV", {
  # source potential definition locations (tolerant to missing files)
  if (file.exists("app/logic/data_manager.R")) source("app/logic/data_manager.R")
  if (file.exists("app/logic/plot_sv.R")) source("app/logic/plot_sv.R")

  f <- file.path("tests", "testthat", "fixtures", "annotsv.tsv")
  testthat::expect_true(file.exists(f))

  df <- NULL
  try(
    {
      df <- load_sv_data(f)
    },
    silent = TRUE
  )

  testthat::expect_true(is.data.frame(df), info = "load_sv_data should return a data.frame")
  testthat::expect_gt(nrow(df), 0)
})
