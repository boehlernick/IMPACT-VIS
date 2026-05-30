# Import the plot_gds module using box
box::use(
  app/logic/plot_gds,
  testthat[expect_equal, expect_gte, expect_identical, expect_length, expect_true, test_that],
)

test_that("chromosome helpers include X, Y, and MT", {
  choices <- plot_gds$chromosome_choices()
  expect_length(choices, 25)
  expect_identical(tail(choices, 3), c("X", "Y", "MT"))

  chr_len_df <- plot_gds$chr_lengths()
  expect_true(all(c("Chromosome", "Length", "cum_length", "cum_start", "Midpoint") %in% names(chr_len_df)))
  expect_identical(tail(chr_len_df$Chromosome, 3), c("X", "Y", "MT"))
})

test_that("normalize_chromosome_values maps legacy encodings", {
  input <- c("1", "chrX", "23", "24", "25", "chrM", "mt", "y")
  expected <- c("1", "X", "X", "Y", "MT", "MT", "MT", "Y")

  expect_identical(plot_gds$normalize_chromosome_values(input), expected)
})

test_that("build_gds_plotly accepts X and MT chromosomes", {
  df <- data.frame(
    Chromosome = c("23", "X", "MT"),
    Position = c(1000, 2000, 3000),
    IMPACT_Score = c(10, 20, 30),
    Tier = c(1, 1, 1),
    REF_dosage = c(0, 0, 0),
    ALT_dosage = c(1, 1, 1),
    VarInfo = c("", "", ""),
    Genes = c("", "", ""),
    stringsAsFactors = FALSE
  )

  result <- plot_gds$build_gds_plotly(df, selected_chr = "X")
  expect_true(is.list(result))
  expect_true(!is.null(result$plot))
  expect_equal(result$y_range, c(0, 100))

  built <- plotly::plotly_build(result$plot)
  expect_gte(length(built$x$data), 1)
  expect_equal(length(built$x$data[[1]]$x), 2)
})
