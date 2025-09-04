# ─────────────────────────────────────────────────────────────────────────────
# File: app/logic/plot_gds.R
# Purpose: Constants, helpers, and functions to build GDS-related plots.
# ─────────────────────────────────────────────────────────────────────────────
box::use(
  ggplot2[
    aes, element_blank, element_line, element_text,
    geom_blank, geom_jitter, geom_vline, ggplot, labs, theme,
    theme_minimal, scale_x_continuous, scale_y_continuous, scale_color_manual
  ],
  plotly[ggplotly],
  stats[setNames],
  utils[head],
)

#' Colors (named vectors) ------------------------------------------------------
#' @export
tier_colors <- function() {
  c("1" = "blue", "2" = "orange", "3" = "purple", "4" = "brown")
}

#' @export
cnv_colors <- function() {
  c("Deletion" = "red", "Duplication" = "blue")
}

#' @export
sv_colors <- function() {
  c(
    "Deletion" = "red", "Duplication" = "blue",
    "Insertion" = "purple", "Inversion" = "orange",
    "Translocation" = "gold", "Other" = "grey"
  )
}

#' Chromosome lengths and derived positions (Mb) --------------------------------
#' Returns a data.frame with Chromosome, Length, cum_length, cum_start, Midpoint
#' @export
chr_lengths <- function() {
  df <- data.frame(
    Chromosome = as.character(1:22),
    Length = c(
      248.96, 242.19, 198.30, 190.21, 181.54, 170.81, 159.35, 145.14, 138.39,
      133.80, 135.09, 133.28, 114.36, 107.04, 101.99, 90.34, 83.26, 80.37,
      58.62, 64.44, 46.71, 50.82
    ),
    stringsAsFactors = FALSE
  )
  df$cum_length <- cumsum(df$Length)
  df$cum_start  <- c(0, head(df$cum_length, -1))
  df$Midpoint   <- df$cum_start + (df$Length / 2)
  df
}

#' Baseline plots ---------------------------------------------------------------
#' Baseline for GDS (empty canvas configured for either "All" or single chr)
#' @export
baseline_gds_plot <- function(chr_len_df, selected_chr = "All") {
  p <- ggplot(data.frame(cum_position = numeric(), IMPACT_Score = numeric())) +
    geom_blank(aes(x = 0, y = 0)) +
    theme_minimal() +
    labs(x = "Chromosome", y = "IMPACT Score") +
    scale_y_continuous(limits = c(0, 100)) +
    theme(
      panel.grid = element_blank(),
      legend.position = "none",
      axis.line = element_line(color = "black")
    )

  if (identical(selected_chr, "All")) {
    p + scale_x_continuous(
      breaks = chr_len_df$cum_start + chr_len_df$Length / 2,
      labels = chr_len_df$Chromosome,
      limits = c(0, max(chr_len_df$cum_length))
    )
  } else {
    p + scale_x_continuous(
      name = "Position (Mb)",
      limits = c(0, max(chr_len_df$Length))
    )
  }
}

#' @export
baseline_sv_plot <- function() {
  ggplot(data.frame(Y = factor(c("Deletion", "Duplication", "Insertion", "Inversion", "Translocation"))),
        aes(x = 0, y = Y)) +
    geom_blank() +
    theme_minimal() +
    labs(x = NULL, y = NULL) +
    theme(
      axis.title.y = element_blank(),
      axis.text.y  = element_text(size = 12),
      axis.ticks.y = element_blank()
    )
}

#' @export
baseline_cnv_plot <- function() {
  ggplot(data.frame(Y = factor("CNVs")), aes(x = 0, y = Y)) +
    geom_blank() +
    theme_minimal() +
    labs(x = NULL, y = NULL) +
    theme(
      axis.title.y = element_blank(),
      axis.text.y  = element_text(size = 12),
      axis.ticks.y = element_blank()
    )
}

#' Tooltip mapping --------------------------------------------------------------
#' Returns a default label -> column mapping used by hover text.
#' @export
default_label_map <- function() {
  list(
    "VarInfo"            = "VarInfo",
    "Genes"              = "Genes",
    "Chromosome"         = "Chromosome",
    "Position"           = "Position",
    "IMPACT Score"       = "IMPACT_Score",
    "IMPACT Calculation" = "IMPACT_Calc",
    "ClinVar"            = "ClinVar",
    "REF"                = "REF",
    "ALT"                = "ALT",
    "Bravo AF"           = "Bravo_AF",
    "ALoFT Prediction"   = "ALoFT_Prediction",
    "ALoFT Score"        = "ALoFT_Score"
  )
}

#' Build hover text vector from a data.frame and selected fields.
#' @param df data.frame containing columns referenced by label_map
#' @param fields character vector of labels to include
#' @param label_map named list label -> column name
#' @return character vector length nrow(df)
#' @export
build_hover_text <- function(df,
                             fields = c("VarInfo", "Genes", "Chromosome", "Position",
                                        "IMPACT Score", "ClinVar", "REF", "ALT", "Bravo AF"),
                             label_map = default_label_map()) {
  if (is.null(df) || nrow(df) == 0L) return(character(0))
  # Pre-validate column existence
  cols <- unname(unlist(label_map[fields], use.names = FALSE))
  cols <- cols[!is.na(cols) & nzchar(cols)]
  cols <- cols[cols %in% names(df)]

  if (length(cols) == 0L) return(rep("", nrow(df)))

  # Construct text row-wise
  apply(df, 1, function(row) {
    parts <- vapply(fields, FUN.VALUE = "", FUN = function(lbl) {
      col <- label_map[[lbl]]
      if (is.null(col) || !(col %in% names(df))) return("")
      val <- row[[col]]
      if (is.null(val) || is.na(val) || identical(val, "")) val <- "NA"
      paste0(lbl, ": ", as.character(val))
    })
    parts <- parts[parts != ""]
    if (!length(parts)) "" else paste(parts, collapse = "<br>")
  })
}

#' Build the GDS plotly object and y-range.
#' @param df data.frame with at least Chromosome, Position, IMPACT_Score, Tier
#' @param selected_chr "All" or a single chromosome as character
#' @param dynamic_y logical; if TRUE, use data-driven y-range else [0,100]
#' @param jitter_height numeric; vertical jitter height
#' @param fields hover fields
#' @return list(plot = plotly, y_range = c(y_min, y_max))
#' @export
build_gds_plotly <- function(df,
                             selected_chr = "All",
                             dynamic_y = FALSE,
                             jitter_height = 0.5,
                             fields = NULL) {
  chr_len_df <- chr_lengths()

  # Placeholder if no data
  if (is.null(df) || nrow(df) == 0L) {
    p0 <- baseline_gds_plot(chr_len_df, selected_chr)
    return(list(plot = ggplotly(p0), y_range = c(0, 100)))
  }

  # Filter by chromosome if needed
  if (!is.null(selected_chr) && !identical(selected_chr, "All")) {
    df <- df[df$Chromosome == as.character(selected_chr), , drop = FALSE]
  }
  if (nrow(df) == 0L) {
    p0 <- baseline_gds_plot(chr_len_df, selected_chr)
    return(list(plot = ggplotly(p0), y_range = c(0, 100)))
  }

  # X variable: Mb, optionally cumulative across chromosomes
  pos_mb <- suppressWarnings(as.numeric(df$Position) / 1e6)
  if (all(is.na(pos_mb))) pos_mb <- rep(NA_real_, nrow(df))

  if (is.null(selected_chr) || identical(selected_chr, "All")) {
    offsets <- setNames(chr_len_df$cum_start, chr_len_df$Chromosome)
    chromosomes <- as.character(df$Chromosome)
    xvar <- pos_mb + as.numeric(offsets[chromosomes])
  } else {
    xvar <- pos_mb
  }

  # y-range
  if (isTRUE(dynamic_y)) {
    y_min <- floor(min(df$IMPACT_Score, na.rm = TRUE))
    y_max <- ceiling(max(df$IMPACT_Score, na.rm = TRUE))
  } else {
    y_min <- 0; y_max <- 100
  }

  # Hover text
  if (is.null(fields) || !length(fields)) {
    fields <- c("VarInfo", "Genes", "Chromosome", "Position",
                "IMPACT Score", "ClinVar", "REF", "ALT", "Bravo AF")
  }
  df2 <- df
  df2$X <- xvar
  df2$Tier <- as.factor(df2$Tier)
  df2$hover_text <- build_hover_text(df2, fields)

  p <- ggplot(df2, aes(x = X, y = IMPACT_Score, color = Tier, text = hover_text)) +
    geom_jitter(height = jitter_height, width = 0, size = 1, alpha = 0.9) +
    theme_minimal() +
    labs(
      x = if (identical(selected_chr, "All")) "Chromosome" else "Position (Mb)",
      y = "IMPACT Score"
    ) +
    theme(
      panel.grid = element_blank(),
      legend.position = "right",
      axis.line = element_line(color = "black")
    ) +
    scale_y_continuous(limits = c(y_min, y_max)) +
    scale_color_manual(values = tier_colors())

  if (identical(selected_chr, "All")) {
    vlines <- chr_len_df$cum_start[-1]
    p <- p +
      geom_vline(xintercept = vlines, linetype = "dotted", color = "lightgray") +
      scale_x_continuous(
        breaks = chr_len_df$cum_start + chr_len_df$Length / 2,
        labels = chr_len_df$Chromosome,
        limits = c(0, max(chr_len_df$cum_length))
      )
  } else {
    chr_len <- chr_len_df$Length[chr_len_df$Chromosome == as.character(selected_chr)]
    if (length(chr_len) == 1L && !is.na(chr_len)) {
      p <- p + scale_x_continuous(
        limits = c(0, chr_len),
        labels = function(x) paste0(round(x, 2), " Mb")
      )
    } else {
      p <- p + scale_x_continuous(
        labels = function(x) paste0(round(x, 2), " Mb")
      )
    }
  }

  plt <- ggplotly(p, tooltip = "text")
  list(plot = plt, y_range = c(y_min, y_max))
}