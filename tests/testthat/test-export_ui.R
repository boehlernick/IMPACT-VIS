box::use(
  app/logic/data_manager,
  app/view/export_ui,
)

impl <- attr(export_ui, "namespace")

build_variant_key <- function(df) {
  ref <- if ("REF_dosage" %in% names(df)) as.character(df$REF_dosage) else ""
  alt <- if ("ALT_dosage" %in% names(df)) as.character(df$ALT_dosage) else ""
  ref[is.na(ref)] <- ""
  alt[is.na(alt)] <- ""
  paste0(df$Chromosome, "_", df$Position, "_", ref, "_", alt)
}

testthat::test_that(
  "build_snv_export reloads curated SNVs outside the current top-N slice",
  {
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

    top_one <- data_manager$load_gds_data(gds_file, num_variants = 1, filters = list())
    top_five <- data_manager$load_gds_data(gds_file, num_variants = 5, filters = list())

    if (is.null(top_one) || is.null(top_five) || nrow(top_five) < 2) {
      testthat::skip("Not enough GDS rows available for export testing")
    }

    top_one$VariantKey <- build_variant_key(top_one)
    top_five$VariantKey <- build_variant_key(top_five)

    missing_key <- setdiff(top_five$VariantKey, top_one$VariantKey)[1]
    if (is.na(missing_key) || !nzchar(missing_key)) {
      testthat::skip("Could not identify a curated SNV outside the top-1 slice")
    }

    states <- list()
    states[[missing_key]] <- list(
      VariantKey = missing_key,
      Class = "High Impact",
      Note = "curated note",
      saved_at = as.POSIXct("2026-05-30 00:00:00", tz = "UTC")
    )

    export_df <- impl$build_snv_export(top_one, gds_file, states)

    testthat::expect_true(is.data.frame(export_df))
    testthat::expect_equal(nrow(export_df), 1L)
    testthat::expect_equal(export_df$VariantKey, missing_key)
    testthat::expect_equal(export_df$Classification, "High Impact")
    testthat::expect_equal(export_df$Note, "curated note")
    testthat::expect_false("ExportSource" %in% names(export_df))
  }
)

testthat::test_that(
  "build_snv_export handles unmatched curated SNVs without bind_rows_fill errors",
  {
    top_one <- data.frame(
      Chromosome = character(0),
      Position = numeric(0),
      IMPACT_Score = numeric(0),
      VarInfo = character(0),
      Genes = character(0),
      Tier = character(0),
      IMPACT_Calc = character(0),
      ClinVar = character(0),
      ClinVar_Disease = character(0),
      REF_dosage = numeric(0),
      ALT_dosage = numeric(0),
      VariantKey = character(0),
      stringsAsFactors = FALSE
    )

    states <- list()
    states[["1_999_0_1"]] <- list(
      VariantKey = "1_999_0_1",
      Class = "High Impact",
      Note = "missing from source",
      saved_at = as.POSIXct("2026-05-30 00:00:00", tz = "UTC")
    )

    export_df <- impl$build_snv_export(top_one, "app/data/Case1_proband_SNV_IMPACT.gds", states)

    testthat::expect_true(is.data.frame(export_df))
    testthat::expect_equal(nrow(export_df), 0L)
  }
)