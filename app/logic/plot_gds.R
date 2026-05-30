box::use(
  ggplot2,
  plotly[ggplotly],
  stats[setNames],
  utils[head],
)

#' Colors (named vectors) ------------------------------------------------------
#' @export
tier_colors <- function() {
  c("1" = "blue", "2" = "orange", "3" = "purple", "4" = "brown")
}

#' Canonical chromosome labels -------------------------------------------------
#' @export
chromosome_choices <- function() {
  c(as.character(1:22), "X", "Y", "MT")
}

#' Normalize chromosome values to canonical display labels.
#' Accepts numeric, character, or factor inputs and maps 23/24/25 and chr-prefixed
#' values to X/Y/MT respectively.
#' @export
normalize_chromosome_values <- function(x) {
  if (is.null(x)) {
    return(x)
  }

  chr <- trimws(as.character(x))
  chr <- sub("^chr", "", chr, ignore.case = TRUE)

  chr[chr %in% c("23")] <- "X"
  chr[chr %in% c("24")] <- "Y"
  chr[chr %in% c("25", "M", "m")] <- "MT"

  numeric_chr <- suppressWarnings(as.integer(chr))
  keep_numeric <- !is.na(numeric_chr) & numeric_chr >= 1L & numeric_chr <= 22L
  chr[keep_numeric] <- as.character(numeric_chr[keep_numeric])

  chr[toupper(chr) %in% c("MT", "M")] <- "MT"
  chr[toupper(chr) == "X"] <- "X"
  chr[toupper(chr) == "Y"] <- "Y"

  chr
}


#' Chromosome lengths and derived positions (Mb) --------------------------------
#' Returns a data.frame with Chromosome, Length, cum_length, cum_start, Midpoint
#' @export
chr_lengths <- function() {
  df <- data.frame(
    Chromosome = chromosome_choices(),
    Length = c(
      248.96, 242.19, 198.30, 190.21, 181.54, 170.81, 159.35, 145.14, 138.39,
      133.80, 135.09, 133.28, 114.36, 107.04, 101.99, 90.34, 83.26, 80.37,
      58.62, 64.44, 46.71, 50.82, 156.04, 57.23, 0.02
    ),
    stringsAsFactors = FALSE
  )
  df$cum_length <- cumsum(df$Length)
  df$cum_start <- c(0, head(df$cum_length, -1))
  df$Midpoint <- df$cum_start + (df$Length/2)
  df
}

#' Baseline plots ---------------------------------------------------------------
#' Baseline for GDS (empty canvas configured for either "All" or single chr)
#' @export
baseline_gds_plot <- function(chr_len_df, selected_chr = "All") {
  if (!is.null(selected_chr) && !identical(selected_chr, "All")) {
    selected_chr <- normalize_chromosome_values(selected_chr)[1]
  }

  p <- ggplot2$ggplot(data.frame(cum_position = numeric(), IMPACT_Score = numeric())) +
    ggplot2$geom_blank(ggplot2$aes(x = 0, y = 0)) +
    ggplot2$theme_minimal() +
    ggplot2$labs(x = "Chromosome", y = "IMPACT Score") +
    ggplot2$scale_y_continuous(limits = c(0, 100)) +
    ggplot2$theme(
      axis.text.x = ggplot2$element_text(angle = 45, hjust = 1, vjust = 1),
      panel.grid = ggplot2$element_blank(),
      legend.position = "none",
      axis.line = ggplot2$element_line(color = "black")
    )

  if (identical(selected_chr, "All")) {
    # add small buffer to left/right so points aren't clipped at edges
    x_min <- 0
    x_max <- max(chr_len_df$cum_length)
    span <- x_max - x_min
    pad <- span * 0.01
    p + ggplot2$scale_x_continuous(
      breaks = chr_len_df$cum_start + chr_len_df$Length/2,
      labels = chr_len_df$Chromosome,
      limits = c(max(0, x_min - pad), x_max + pad)
    )
  } else {
    # single-chromosome view: add small padding to avoid clipping
    chr_len <- chr_len_df$Length[chr_len_df$Chromosome == as.character(selected_chr)]
    x_min <- 0
    x_max <- if (length(chr_len) == 1L && !is.na(chr_len)) chr_len else max(chr_len_df$Length)
    span <- x_max - x_min
    pad <- span * 0.10
    p + ggplot2$scale_x_continuous(
      name = "Position (Mb)",
      limits = c(max(0, x_min - pad), x_max + pad)
    )
  }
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
    "ClinVar Disease"    = "ClinVar_Disease",
    "REF"                = "REF_dosage",
    "ALT"                = "ALT_dosage",
    "Bravo AF"           = "Bravo_AF",
    "ALoFT Prediction"   = "ALoFT_Prediction",
    "ALoFT Score"        = "ALoFT_Score"
  )
}

#' Truncate long strings at word/item boundaries and add an ellipsis.
#' @param x character scalar (or NA)
#' @param max_chars integer maximum display width
#' @param suffix string appended when truncated (default: "…")
#' @export
truncate_smart <- function(x, max_chars = 120L, suffix = "\u2026") {
  if (is.null(x) || is.na(x) || !nzchar(x)) {
    return(x)
  }
  x <- as.character(x)

  # Already short enough?
  if (nchar(x, type = "width") <= max_chars) {
    return(x)
  }

  # Hard cut, then try to back up to a "nice" break character
  cut <- substr(x, 1, max_chars)
  brks <- gregexpr("[,;| / \\s]", cut, perl = TRUE)[[1]]
  if (!is.null(brks) && length(brks) > 0L && brks[1] != -1L) {
    idx <- max(brks)
    if (idx > 1L) cut <- substr(cut, 1, idx - 1L)
  }
  paste0(cut, suffix)
}


#' Build hover text vector from a data.frame and selected fields.
#' @param df data.frame containing columns referenced by label_map
#' @param fields character vector of labels to include
#' @param label_map named list label -> column name
#' @param truncate_map optional named list label -> max_chars for truncation
#' @param trunc_suffix string appended when truncated ("…")
#' @return character vector length nrow(df)
#' @export
build_hover_text <- function(
  df,
  fields = c(
    "VarInfo", "Genes", "Chromosome", "Position",
    "IMPACT Score", "ClinVar", "ClinVar Disease", "REF", "ALT", "Bravo AF"
  ),
  label_map = default_label_map(),
  truncate_map = NULL,
  trunc_suffix = "\u2026"
) {
  if (is.null(df) || nrow(df) == 0L) {
    return(character(0))
  }

  # Pre-validate column existence
  cols <- unname(unlist(label_map[fields], use.names = FALSE))
  cols <- cols[!is.na(cols) & nzchar(cols)]
  cols <- cols[cols %in% names(df)]
  if (length(cols) == 0L) {
    return(rep("", nrow(df)))
  }

  # Construct text row-wise
  apply(df, 1, function(row) {
    parts <- vapply(fields, FUN.VALUE = "", FUN = function(lbl) {
      col <- label_map[[lbl]]
      if (is.null(col) || !(col %in% names(df))) {
        return("")
      }
      val <- row[[col]]
      if (is.null(val) || is.na(val) || identical(val, "")) val <- "NA"
      val <- as.character(val)

      # Truncate only for selected labels
      if (!is.null(truncate_map) && lbl %in% names(truncate_map)) {
        val <- truncate_smart(val, max_chars = as.integer(truncate_map[[lbl]]), suffix = trunc_suffix)
      }

      paste0(lbl, ": ", val)
    })
    parts <- parts[parts != ""]
    if (!length(parts)) "" else paste(parts, collapse = "<br>")
  })
}


#' Build the GDS plotly object and y-range.
#' @param df data.frame with at least Chromosome, Position, IMPACT_Score, Tier, REF, ALT
#' @param selected_chr "All" or a single chromosome as character
#' @param dynamic_y logical; if TRUE, use data-driven y-range else [0,100]
#' @param jitter_height numeric; vertical jitter height
#' @param fields hover fields
#' @param source optional string used to set plotly "source" so clicks can be captured via event_data(..., source=)
#' @param variant_states optional named list or data.frame describing per-variant
#'   annotations keyed by VariantKey (chr_pos_ref_alt). Values should include $class
#'   and $note
#' @return list(plot = plotly, y_range = c(y_min, y_max))
#' @export
build_gds_plotly <- function(df,
                             selected_chr = "All",
                             dynamic_y = FALSE,
                             jitter_height = 0.5,
                             fields = NULL,
                             source = NULL,
                             variant_states = NULL) {
  chr_len_df <- chr_lengths()

  if (!is.null(selected_chr) && !identical(selected_chr, "All")) {
    selected_chr <- normalize_chromosome_values(selected_chr)[1]
  }

  # Placeholder if no data
  if (is.null(df) || nrow(df) == 0L) {
    p0 <- baseline_gds_plot(chr_len_df, selected_chr)
    return(list(plot = ggplotly(p0), y_range = c(0, 100)))
  }

  if ("Chromosome" %in% names(df)) {
    df$Chromosome <- normalize_chromosome_values(df$Chromosome)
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
  pos_mb <- suppressWarnings(as.numeric(df$Position)/1e6)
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
    # expand dynamic range by 20% to avoid clipping from jitter; clamp to [0,100]
    yrange <- y_max - y_min
    pad_y <- yrange * 0.20
    if (is.na(pad_y) || !is.finite(pad_y)) pad_y <- 0
    y_min <- max(0, y_min - pad_y)
    y_max <- min(100, y_max + pad_y)
  } else {
    y_min <- 0
    y_max <- 100
  }

  # Hover text
  if (is.null(fields) || !length(fields)) {
    fields <- c(
      "VarInfo", "Genes", "Chromosome", "Position",
      "IMPACT Score", "ClinVar", "ClinVar Disease", "REF", "ALT", "Bravo AF"
    )
  }
  df2 <- df
  df2$X <- xvar
  df2$Tier <- as.factor(df2$Tier)

  # Cap ClinVar Disease to 140 chars with an ellipsis
  df2$hover_text <- build_hover_text(
    df2,
    fields = fields,
    truncate_map = list("ClinVar Disease" = 140)
  )

  # Variant key used to identify points across sessions: Chromosome_Position_REF_ALT
  # Preserve numeric ALT dosage for visual decisions, but keep string version for VariantKey
  df2$ALT_dosage <- as.numeric(df$ALT_dosage)
  df2$REF_str <- ifelse(is.null(df2$REF_dosage) | is.na(df2$REF_dosage), "", as.character(df2$REF_dosage))
  df2$ALT_str <- ifelse(is.null(df2$ALT_dosage) | is.na(df2$ALT_dosage), "", as.character(df2$ALT_dosage))
  df2$VariantKey <- paste0(df2$Chromosome, "_", df2$Position, "_", df2$REF_str, "_", df2$ALT_str)

  # Remove variants with ALT dosage == 0 (do not plot)
  if (!is.null(df2$ALT_dosage)) {
    keep_idx <- which(is.na(df2$ALT_dosage) | df2$ALT_dosage != 0)
    if (length(keep_idx) == 0L) {
      p0 <- baseline_gds_plot(chr_len_df, selected_chr)
      return(list(plot = ggplotly(p0), y_range = c(y_min, y_max)))
    }
    df2 <- df2[keep_idx, , drop = FALSE]
  }

  # Default visual attributes
  df2$Size <- 2
  # Determine shape solely from ALT dosage: 1 -> circle, >=2 -> diamond
  df2$Shape <- ifelse(!is.na(df2$ALT_dosage) & df2$ALT_dosage >= 2, "diamond", "circle")
  # Use shapes that support fill and stroke (21=circle, 23=diamond)
  shape_map <- c(circle = 21, diamond = 23, triangle = 24, square = 22)

  # Visual controls for fill (Tier), border color and stroke, and alpha
  df2$FillTier <- df2$Tier
  df2$Border <- "transparent"
  df2$Stroke <- 0.5
  df2$Alpha <- 0.9

  # Apply any variant_states overrides (list keyed by VariantKey or data.frame with VariantKey, Class, Note)
  if (!is.null(variant_states)) {
    if (is.data.frame(variant_states) && "VariantKey" %in% names(variant_states)) {
      vs_list <- split(variant_states, seq_len(nrow(variant_states)))
      named_vs <- list()
      for (r in vs_list) named_vs[[as.character(r$VariantKey)]] <- as.list(r)
      variant_states <- named_vs
    }
    if (is.list(variant_states) && length(variant_states) > 0) {
      for (k in names(variant_states)) {
        idx <- which(df2$VariantKey == k)
        if (length(idx) == 0) next
        vst <- variant_states[[k]]
        cls <- if (!is.null(vst$class)) vst$class else if (!is.null(vst$Class)) vst$Class else NULL
        # Map classes to size/stroke/alpha only (do NOT change shape)
        if (!is.null(cls)) {
          if (cls == "High Impact") {
            df2$Size[idx] <- 4
            df2$Border[idx] <- "black"
            df2$Stroke[idx] <- .75
            df2$Alpha[idx] <- 0.95
          } else if (cls == "Potential Candidate") {
            df2$Size[idx] <- 3
            df2$Stroke[idx] <- 0.8
          } else if (cls == "Discard") {
            df2$Size[idx] <- 0.75
            df2$Alpha[idx] <- 30
          }
        }
      }
    }
  }

  p <- ggplot2$ggplot(
    df2,
    ggplot2$aes(
      x = X, y = IMPACT_Score, fill = FillTier, text = hover_text,
      key = VariantKey, shape = Shape, size = Size, alpha = Alpha,
      colour = Border, stroke = Stroke
    )
  ) +
    ggplot2$geom_jitter(height = jitter_height, width = 0) +
    ggplot2$theme_minimal() +
    ggplot2$labs(
      x = if (identical(selected_chr, "All")) "Chromosome" else "Position (Mb)",
      y = "IMPACT Score"
    ) +
    ggplot2$theme(
      axis.text.x = ggplot2$element_text(angle = 45, hjust = 1, vjust = 1),
      panel.grid = ggplot2$element_blank(),
      legend.position = "none",
      axis.line = ggplot2$element_line(color = "black")
    ) +
    ggplot2$scale_y_continuous(limits = c(y_min, y_max)) +
    ggplot2$scale_fill_manual(values = tier_colors()) +
    # map friendly shape names to ggplot shape codes and preserve sizes as raw values
    ggplot2$scale_shape_manual(values = shape_map, guide = FALSE) +
    ggplot2$scale_size_identity() +
    ggplot2$scale_colour_identity() +
    ggplot2$scale_alpha_identity()

  if (identical(selected_chr, "All")) {
    vlines <- chr_len_df$cum_start[-1]
    # add small buffer left/right to avoid clipping points at edges
    x_min <- 0
    x_max <- max(chr_len_df$cum_length)
    span <- x_max - x_min
    pad <- span * 0.01
    p <- p +
      ggplot2$geom_vline(xintercept = vlines, linetype = "dotted", color = "lightgray") +
      ggplot2$scale_x_continuous(
        breaks = chr_len_df$cum_start + chr_len_df$Length/2,
        labels = chr_len_df$Chromosome,
        limits = c(max(0, x_min - pad), x_max + pad)
      )
  } else {
    chr_len <- chr_len_df$Length[chr_len_df$Chromosome == as.character(selected_chr)]
    x_min <- 0
    x_max <- if (length(chr_len) == 1L && !is.na(chr_len)) chr_len else max(chr_len_df$Length)
    span <- x_max - x_min
    pad <- span * 0.01
    p <- p + ggplot2$scale_x_continuous(
      limits = c(max(0, x_min - pad), x_max + pad),
      labels = function(x) paste0(round(x, 2), " Mb")
    )
  }

  # Build the interactive plotly object without assigning a source here.
  # The combined subplot will take responsibility for setting a single
  # source and registering the click event to avoid duplicate sources.
  plt <- ggplotly(p, tooltip = "text")
  list(plot = plt, y_range = c(y_min, y_max))
}
