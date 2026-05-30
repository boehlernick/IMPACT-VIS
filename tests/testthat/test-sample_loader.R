box::use(
  app/logic/sample_loader,
)

fixture_path <- function(rel_path) {
  if (file.exists(rel_path)) {
    return(rel_path)
  }

  file.path("..", "..", rel_path)
}

test_that("load_sample_files reports partial failures from invalid optional files", {
  if (!requireNamespace("SeqArray", quietly = TRUE)) {
    skip("SeqArray not installed")
  }

  gds_fixture <- fixture_path("app/data/test_sample_SNV_IMPACT.gds")
  expect_true(file.exists(gds_fixture))

  temp_dir <- withr::local_tempdir()
  expect_true(file.copy(gds_fixture, file.path(temp_dir, "sample_SNV_IMPACT.gds")))

  writeLines(
    c("not", "a", "valid", "sv", "file"),
    file.path(temp_dir, "sample_SV_IMPACT.tsv")
  )

  result <- expect_no_warning(sample_loader$load_sample_files("sample", temp_dir))

  expect_true(result$any_data_loaded)
  expect_true(result$partial_failure)
  expect_true(is.data.frame(result$gds))
  expect_null(result$sv)
  expect_true(length(result$errors) >= 1)
  expect_match(paste(result$errors, collapse = "\n"), "SV:")
  expect_equal(result$warnings, result$errors)
})

test_that("load_sample_files reports a missing sample bundle", {
  temp_dir <- withr::local_tempdir()

  result <- sample_loader$load_sample_files("missing_sample", temp_dir)

  expect_false(result$any_data_loaded)
  expect_false(result$partial_failure)
  expect_true(length(result$errors) >= 1)
  expect_match(result$errors[[1]], "No files found for sample")
  expect_length(result$warnings, 0)
})