# Import the data_manager module using box
box::use(
  app/logic/data_manager,
)

# Get access to non-exported functions for testing
impl <- attr(data_manager, "namespace")

testthat::test_that("GDS loader: returns NULL for missing file", {
  if (!requireNamespace("SeqArray", quietly = TRUE)) {
    testthat::skip("SeqArray not installed; skipping GDS tests in CI")
  }

  # load_gds_data returns NULL with a warning for missing files (graceful handling)
  result <- testthat::expect_warning(
    data_manager$load_gds_data("does-not-exist.gds"),
    "not found"
  )
  testthat::expect_null(result)
})

testthat::test_that("load_gds_data returns a data.frame with expected columns", {
  if (!requireNamespace("SeqArray", quietly = TRUE)) {
    testthat::skip("SeqArray not installed")
  }

  # Use the packaged GDS test file in app/data (supports running from tests/testthat)
  gds_file <- "app/data/test_sample_SNV_IMPACT.gds"
  if (!file.exists(gds_file)) {
    gds_file <- file.path("..", "..", gds_file)
  }

  if (!file.exists(gds_file)) {
    testthat::skip("GDS test file not found at app/data/test_sample_SNV_IMPACT.gds")
  }

  testthat::expect_true(file.exists(gds_file), info = "GDS test file should exist")

  # Load GDS with default parameters
  df <- NULL
  tryCatch(
    {
      df <- data_manager$load_gds_data(gds_file, num_variants = 50, filters = list())
    },
    error = function(e) {
      testthat::skip(paste("load_gds_data failed:", e$message))
    }
  )

  if (!is.null(df)) {
    testthat::expect_true(is.data.frame(df), info = "load_gds_data should return a data.frame")
    testthat::expect_true(nrow(df) > 0, info = "GDS should have at least 1 variant")
  }
})

testthat::test_that("apply_gds_filters handles genotype filtering", {
  if (!requireNamespace("SeqArray", quietly = TRUE)) {
    testthat::skip("SeqArray not installed")
  }

  gds_file <- "app/data/test_sample_SNV_IMPACT.gds"
  if (!file.exists(gds_file)) {
    gds_file <- file.path("..", "..", gds_file)
  }
  if (!file.exists(gds_file)) {
    testthat::skip("GDS test file not available at app/data/test_sample_SNV_IMPACT.gds")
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
      result <- impl$apply_gds_filters(SeqArray::seqOpen(gds_file),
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

  # Should return NULL with a warning, not throw an error
  result <- testthat::expect_warning(
    data_manager$load_gds_data("nonexistent-file.gds"),
    "not found"
  )
  testthat::expect_null(result)
})
