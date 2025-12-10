# ─────────────────────────────────────────────────────────────────────────────
# File: app/logic/plot_combine.R
# Purpose: Combine subplots and apply final layout/shapes.
# ─────────────────────────────────────────────────────────────────────────────
box::use(
  magrittr[`%>%`],
  plotly[layout, subplot],
)

box::use(
  app/logic/plot_gds[chr_lengths],
)

#' Compose the 3-row subplot and apply layout
#' @param sv_plot plotly; @param cnv_plot plotly; @param gds list(plot, y_range)
#' @param selected_chr "All" or single chromosome
#' @return plotly object
#' @export
combine_plots <- function(sv_plot, cnv_plot, gds, selected_chr = "All", source = NULL) {
  chr_len_df <- chr_lengths()

  p_base <- subplot(
    sv_plot,
    cnv_plot,
    gds$plot,
    nrows = 3,
    shareX = TRUE,
    titleY = TRUE,
    heights = c(0.2, 0.1, 0.7)
  )

  # X axis layout
  xaxis_list <- if (identical(selected_chr, "All")) {
    list(
      title = "Chromosome",
      tickvals = chr_len_df$cum_start + chr_len_df$Length/2,
      ticktext = chr_len_df$Chromosome,
      tickmode = "array",
      range = c(0, max(chr_len_df$cum_length))
    )
  } else {
    list(title = "Position (Mb)")
  }

  # y3 range from gds$y_range
  yaxis3_list <- list(
    title = "IMPACT Score",
    autorange = FALSE,
    range = gds$y_range,
    tickmode = "auto",
    nticks = 10
  )

  p <- p_base %>% layout(xaxis = xaxis_list, yaxis3 = yaxis3_list)

  # Chromosome boundary shapes across bottom panel when viewing "All"
  if (identical(selected_chr, "All")) {
    vlines <- chr_len_df$cum_start[-1]
    shapes <- lapply(vlines, function(xv) {
      list(
        type = "line", x0 = xv, x1 = xv, xref = "x",
        y0 = gds$y_range[1], y1 = gds$y_range[2], yref = "y3",
        line = list(color = "grey50", dash = "dash", width = 0.7)
      )
    })
    p <- p %>% layout(shapes = shapes)
  }

  # If a source is supplied, register the plotly_click event for the
  # combined plot so that a single source ID is used site-wide.
  if (!is.null(source) && nzchar(source)) {
    # Attach the source id to the plotly object so event_data(..., source=)
    # can reference it. Setting the internal x$source field is what
    # plotly uses to associate events with a source id.
    try(
      {
        p$x$source <- source
      },
      silent = TRUE
    )
    # Register the click event once on the combined plot
    # p <- plotly::event_register(p, 'plotly_click')
  }

  p
}
