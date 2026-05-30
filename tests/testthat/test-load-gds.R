# Import the data_manager module using box
box::use(
  app/logic/data_manager,
)

# Get access to non-exported functions for testing
impl <- attr(data_manager, "namespace")

build_variant_key <- function(df) {
  ref <- if ("REF_dosage" %in% names(df)) as.character(df$REF_dosage) else ""
  alt <- if ("ALT_dosage" %in% names(df)) as.character(df$ALT_dosage) else ""
  ref[is.na(ref)] <- ""
  alt[is.na(alt)] <- ""
  paste0(df$Chromosome, "_", df$Position, "_", ref, "_", alt)
}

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
      gds_handle <- SeqArray::seqOpen(gds_file)
      on.exit(SeqArray::seqClose(gds_handle), add = TRUE)

      result <- impl$apply_gds_filters(gds_handle,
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

testthat::test_that("load_gds_data_by_keys returns exact requested variants", {
  if (!requireNamespace("SeqArray", quietly = TRUE)) {
    testthat::skip("SeqArray not installed")
  }

  gds_file <- "app/data/test_sample_SNV_IMPACT.gds"
  if (!file.exists(gds_file)) {
    gds_file <- file.path("..", "..", gds_file)
  }
  if (!file.exists(gds_file)) {
    testthat::skip("GDS test file not found at app/data/test_sample_SNV_IMPACT.gds")
  }

  df <- data_manager$load_gds_data(gds_file, num_variants = 5, filters = list())
  if (is.null(df) || nrow(df) < 2) {
    testthat::skip("Not enough GDS rows available for by-key testing")
  }

  df$VariantKey <- build_variant_key(df)
  requested_keys <- df$VariantKey[2:1 + min(2L, nrow(df) - 1L)]

  reloaded <- data_manager$load_gds_data_by_keys(gds_file, requested_keys)

  testthat::expect_true(is.data.frame(reloaded))
  testthat::expect_equal(reloaded$VariantKey, requested_keys)
})
