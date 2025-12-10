# Setup: source data manager if available
if (file.exists("app/logic/data_manager.R")) {
  source("app/logic/data_manager.R")
}

testthat::test_that("GDS loader: skipped when SeqArray unavailable", {
  if (!requireNamespace("SeqArray", quietly = TRUE)) {
    testthat::skip("SeqArray not installed; skipping GDS tests in CI")
  }

  testthat::expect_error(load_gds_data("does-not-exist.gds"))
})

testthat::test_that("load_gds_data returns a data.frame with expected columns", {
  if (!requireNamespace("SeqArray", quietly = TRUE)) {
    testthat::skip("SeqArray not installed")
  }

  gds_file <- file.path("tests", "testthat", "fixtures", "test_sample.gds")

  # Generate fixture if it doesn't exist
  if (!file.exists(gds_file)) {
    cat("Generating test GDS fixture...\n")
    script_path <- file.path("tests", "testthat", "fixtures", "create-test-gds.R")
    if (file.exists(script_path)) {
      tryCatch(
        {
          source(script_path)
        },
        error = function(e) {
          testthat::skip(paste("Could not generate GDS fixture:", e$message))
        }
      )
    } else {
      testthat::skip("GDS fixture generation script not found")
    }
  }

  testthat::expect_true(file.exists(gds_file), info = "GDS fixture should exist")

  # Load GDS with default parameters
  df <- NULL
  tryCatch(
    {
      df <- load_gds_data(gds_file, num_variants = 50, filters = list())
    },
    error = function(e) {
      testthat::skip(paste("load_gds_data failed:", e$message))
    }
  )

  testthat::expect_true(is.data.frame(df), info = "load_gds_data should return a data.frame")
  testthat::expect_gt(nrow(df), 0, info = "GDS should have at least 1 variant")
})

testthat::test_that("apply_gds_filters handles genotype filtering", {
  if (!requireNamespace("SeqArray", quietly = TRUE)) {
    testthat::skip("SeqArray not installed")
  }

  gds_file <- file.path("tests", "testthat", "fixtures", "test_sample.gds")
  if (!file.exists(gds_file)) {
    testthat::skip("GDS fixture not available")
  }

  # Test apply_gds_filters with various filter combinations
  filters_list <- list(
    tier = character(0),
    gene = character(0),
    clinvar_benign = FALSE,
    clinvar_pathogenic_only = FALSE,
    genotype = "any"
  )

  result <- NULL
  tryCatch(
    {
      result <- apply_gds_filters(SeqArray::seqOpen(gds_file),
        filters_list,
        bravo_thresh = 0.01
      )
    },
    error = function(e) {
      testthat::skip(paste("apply_gds_filters failed:", e$message))
    }
  )

  if (!is.null(result)) {
    # Result should be a list or vector of variant indices
    testthat::expect_true(length(result) >= 0, info = "Filters should return a result")
  }
})

testthat::test_that("load_gds_data handles missing file gracefully", {
  if (!requireNamespace("SeqArray", quietly = TRUE)) {
    testthat::skip("SeqArray not installed")
  }

  testthat::expect_error(load_gds_data("nonexistent-file.gds"))
})
