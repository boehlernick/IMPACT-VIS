#!/usr/bin/env Rscript
# CNV plot helpers
box::use(
  ggplot2[ggplot, aes, geom_blank, theme_minimal, labs],
)

#' CNV colors
#' @export
cnv_colors <- function() {
  c("Deletion" = "red", "Duplication" = "blue")
}

#' Baseline CNV ggplot
#' @export
baseline_cnv_plot <- function() {
  ggplot(data.frame(Y = factor("CNVs")), aes(x = 0, y = Y)) +
    geom_blank() +
    theme_minimal() +
    labs(x = NULL, y = NULL)
}

#' Convert to plotly
#' @export
baseline_cnv_plotly <- function() {
  baseline_cnv_plot() |> plotly::ggplotly()
}
