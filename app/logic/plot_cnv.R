#!/usr/bin/env Rscript
# CNV plot helpers
box::use(
  ggplot2[ggplot, aes, geom_blank, geom_point, geom_segment, theme_minimal, 
          labs, scale_colour_manual],
  stats[setNames],
  readr[read_tsv],
)

box::use(
  app/logic/plot_gds[chr_lengths]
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


#' Load CNV tab-delimited file and return a tidy data.frame
#' Expected file format: tab-separated with no header where the 2nd column
#' contains an identifier like "... .<chr>.<start>.<end>.<TYPE>" (e.g. ".7.44225203.44228220.DEL").
#' @export
load_cnv_data <- function(cnv_path) {
  if (is.null(cnv_path) || !fs::file_exists(cnv_path)) return(NULL)
  # Read without headers; preserve columns as V1, V2, ...
  df <- read_tsv(cnv_path, col_names = FALSE, show_col_types = FALSE)
  if (ncol(df) < 2) return(NULL)

  idcol <- as.character(df[[2]])
  parts <- strsplit(idcol, "\\.")
  parsed <- lapply(parts, function(p) {
    # Expect at least 4 dot-separated parts after the prefix (chr, start, end, type)
    n <- length(p)
    if (n < 4) return(list(chr = NA, start = NA_real_, end = NA_real_, type = NA_character_))
    # For ids like "prefix.<chr>.<start>.<end>.<TYPE>" the last 4 elements are chr,start,end,type
    # In many files the first element may itself contain dots; we therefore pick from the end.
    type <- p[[n]]
    end  <- suppressWarnings(as.numeric(p[[n-1]]))
    start <- suppressWarnings(as.numeric(p[[n-2]]))
    chr  <- p[[n-3]]
    list(chr = chr, start = start, end = end, type = type)
  })

  parsed_df <- do.call(rbind, lapply(parsed, function(x) data.frame(Chromosome = as.character(x$chr),
                                                                    Start = as.numeric(x$start),
                                                                    End = as.numeric(x$end),
                                                                    Type = as.character(x$type),
                                                                    stringsAsFactors = FALSE)))

  # attach original raw row for reference
  out <- cbind(parsed_df, data.frame(Raw = idcol, stringsAsFactors = FALSE))
  out
}


#' Build a CNV plotly object from a CNV data.frame
#' @param cnv_df data.frame from `load_cnv_data()` with Chromosome, Start, End, Type
#' @param chr_len_df data.frame returned by `plot_gds::chr_lengths()` (must contain Chromosome and cum_start)
#' @param selected_chr "All" or single chromosome string
#' @export
build_cnv_plotly <- function(cnv_df, chr_len_df = NULL, selected_chr = "All") {

  if (is.null(cnv_df) || nrow(cnv_df) == 0) return(baseline_cnv_plotly())
  # If chromosome lengths provided and viewing All, convert to cumulative positions
  df <- cnv_df
  df$Chromosome <- as.character(df$Chromosome)

  if (!is.null(chr_len_df) && identical(selected_chr, "All")) {
    # ensure chr_len_df Chromosome are character for matching
    chr_len_df$Chromosome <- as.character(chr_len_df$Chromosome)
    cs <- setNames(chr_len_df$cum_start, chr_len_df$Chromosome)
    df$cum_start_chr <- cs[df$Chromosome]
    df$cum_start_chr[is.na(df$cum_start_chr)] <- 0
    df$xstart <- df$cum_start_chr + df$Start
    df$xend   <- df$cum_start_chr + df$End
    xlab <- NULL
  } else {
    # single chromosome view: use positions directly
    df$xstart <- df$Start
    df$xend   <- df$End
    xlab <- "Position (bp)"
  }

  # Short friendly type labels
  df$Type <- ifelse(grepl("DEL", df$Type, ignore.case = TRUE), "Deletion",
                    ifelse(grepl("DUP", df$Type, ignore.case = TRUE), "Duplication", df$Type))

  # small vertical placement: map Type to factor levels
  df$Type <- factor(df$Type, levels = unique(df$Type))
print(summary(df))

# Test single Y factor
df$Y <- factor("CNVs")


  # Build ggplot: horizontal segments for CNVs across x; y is Type so deletions/dups stack
  p <- ggplot(df, aes(x = Start, y = Y, colour = Type)) +
   # geom_segment(linewidth = 4, alpha = 0.8) +
    geom_point(shape = 25) +
    theme_minimal() +
    labs(x = xlab, y = NULL) +
    scale_colour_manual(values = cnv_colors())

  # convert to plotly
  plotly::ggplotly(p)
  
  


}
