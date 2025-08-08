box::use(
  ggplot2[
    ggplot, aes, geom_blank, geom_segment, geom_point, geom_vline,
    scale_color_manual, scale_fill_manual, scale_shape_manual, scale_x_continuous,
    scale_y_continuous, labs, theme_minimal, theme, element_blank,
    element_line, element_text, position_jitter
  ],
  plotly[ggplotly, subplot, layout, event_register]
)

#' Build Combined Genome Plot
#'
#' Pure function taking processed SV, CNV, and SNV data plus genome coordinates
#' and UI parameters, returning a Plotly object with three stacked subplots.
#'
#' @export
build_combined_plot <- function(
    sv_df,
    cnv_df,
    snv_df,
    genome_df,
    selected_chr = "All",
    dynamic_y_axis = TRUE,
    tooltip_vars = character(),
    jitter_height = 0.5,
    colors = list(
      tier_colors = NULL,
      sv_colors   = NULL,
      cnv_colors  = NULL
    )
) {
  # Helper for empty baseline plot
  baseline <- function(y_levels) {
    ggplot(data.frame(Y = factor(y_levels, levels = y_levels)), aes(x = 0, y = Y)) +
      geom_blank() +
      theme_minimal() +
      labs(x = NULL, y = NULL) +
      theme(
        panel.grid    = element_blank(),
        axis.title.y  = element_blank(),
        axis.text.y   = element_text(size = 12),
        axis.ticks.y  = element_blank()
      )
  }
  
  # SV subplot
  sv_levels <- c("Deletion", "Duplication", "Insertion", "Inversion", "Translocation")
  p_sv <- if (nrow(sv_df) == 0) {
    baseline(sv_levels)
  } else {
    ggplot(sv_df, aes(x = cum_mid_position, y = factor(Type, levels = sv_levels), text = tooltip)) +
      geom_segment(aes(xend = cum_end_position, yend = Type), linewidth = 0.5) +
      geom_point(aes(color = Type, shape = Shape, alpha = alpha), size = 3) +
      scale_color_manual(values = colors$sv_colors) +
      scale_shape_manual(values = c(circle = 16, diamond = 18)) +
      theme_minimal() +
      theme(panel.grid = element_blank(), legend.position = "none")
  }
  
  # CNV subplot
  cnv_level <- "CNVs"
  p_cnv <- if (nrow(cnv_df) == 0) {
    baseline(cnv_level)
  } else {
    ggplot(cnv_df, aes(x = cum_mid_position, y = cnv_level, text = tooltip)) +
      geom_segment(aes(xend = cum_mid_position), linewidth = 0.5) +
      geom_point(
        aes(color = Type, fill = Type, alpha = ifelse(QC == "Passed", 1, 0.2)),
        shape = 25, size = 4
      ) +
      scale_color_manual(values = colors$cnv_colors) +
      scale_fill_manual(values = colors$cnv_colors) +
      theme_minimal() +
      theme(panel.grid = element_blank(), legend.position = "none")
  }
  
  # SNV subplot
  p_snv <- if (nrow(snv_df) == 0) {
    ggplot(data.frame(cum_position = numeric(), IMPACT_Score = numeric()),
           aes(x = cum_position, y = IMPACT_Score)) +
      geom_blank() +
      theme_minimal() +
      labs(x = "Chromosome", y = "IMPACT Score") +
      scale_y_continuous(limits = c(0, 100))
  } else {
    base_snv <- ggplot(snv_df, aes(x = cum_position, y = IMPACT_Score, text = tooltip)) +
      geom_vline(xintercept = c(0, genome_df$cum_length), linetype = "dotted") +
      geom_point(
        aes(fill = as.factor(Tier), shape = Shape),
        position = position_jitter(height = jitter_height),
        stroke = 0.5, size = 2.5
      ) +
      scale_fill_manual(values = colors$tier_colors) +
      scale_shape_manual(values = c(circle = 21, diamond = 23, triangle = 24)) +
      theme_minimal() +
      theme(panel.grid = element_blank(), legend.position = "none") +
      labs(x = "Chromosome", y = "IMPACT Score")
    
    if (selected_chr == "All") {
      base_snv +
        scale_x_continuous(
          breaks = genome_df$cum_start + genome_df$Length / 2,
          labels = genome_df$Chromosome,
          limits = c(0, max(genome_df$cum_length))
        )
    } else {
      base_snv +
        scale_x_continuous(name = "Position (Mb)", limits = range(snv_df$Position_Mb, na.rm = TRUE))
    }
  }
  
  # Convert to plotly
  plt_sv  <- ggplotly(p_sv,  tooltip = "text")
  plt_cnv <- ggplotly(p_cnv, tooltip = "text")
  plt_snv <- ggplotly(p_snv, tooltip = "text")
  
  # Combine subplots
  p_combined <- subplot(
    plt_sv, plt_cnv, plt_snv,
    nrows    = 3,
    shareX   = TRUE,
    titleY   = TRUE,
    heights  = c(0.2, 0.1, 0.7)
  ) %>%
    layout(
      xaxis     = list(title = if (selected_chr == "All") "Chromosome" else "Position (Mb)"),
      yaxis3    = list(autorange = dynamic_y_axis)
    ) %>%
    event_register("plotly_click")
  
  p_combined
}
