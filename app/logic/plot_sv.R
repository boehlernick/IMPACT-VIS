#!/usr/bin/env Rscript
# SV plot helpers
box::use(
  ggplot2[ggplot, aes, geom_blank, theme_minimal, labs],
)

#' SV colors
#' @export
sv_colors <- function() {
  c(
    "Deletion" = "red", "Duplication" = "blue",
    "Insertion" = "purple", "Inversion" = "orange",
    "Translocation" = "gold", "Other" = "grey"
  )
}

#' Baseline SV ggplot
#' @export
baseline_sv_plot <- function() {
  ggplot(data.frame(Y = factor(c("Deletion", "Duplication", "Insertion", "Inversion", "Translocation"))),
        aes(x = 0, y = Y)) +
    geom_blank() +
    theme_minimal() +
    labs(x = NULL, y = NULL)
}

#' Convert to plotly
#' @export
baseline_sv_plotly <- function() {
  baseline_sv_plot() |> plotly::ggplotly()
}
