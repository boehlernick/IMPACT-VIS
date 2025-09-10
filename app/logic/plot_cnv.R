#!/usr/bin/env Rscript
# CNV plot helpers
box::use(
  ggplot2[ggplot, aes, geom_blank, theme_minimal, labs, geom_segment, geom_point, scale_color_manual, scale_fill_manual, theme, element_text, element_blank],
  plotly[ggplotly],
  utils[read.table],
  magrittr[`%>%`],
  tidyr[separate],
  dplyr[mutate, filter],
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
  baseline_cnv_plot() |> ggplotly()
}


#' Load CNV tab-delimited file
#' @export
load_cnv_data <- function(cnv_path) {
  if (is.null(cnv_path) || !fs::file_exists(cnv_path)) 
    warning("No CNV file found for the selected sample.") & return(NULL)
  # Open file
  cnv <- read.table(cnv_path, header = FALSE, sep = "\t", stringsAsFactors = FALSE)
  colnames(cnv) <- c("ID", "Sample.Chr.Start.End.Type", "QC", "Rationale", "Notes", "Time", "User")
  cnv <- cnv %>%
    separate(Sample.Chr.Start.End.Type, into = c("Sample", "Chr", "Start", "End", "Type"), sep = "\\.", extra = "merge") %>%
    mutate(Start = as.numeric(Start), End = as.numeric(End), Midpoint = (Start + End) / 2, Size = End - Start) %>%
    filter(!is.na(Start) & !is.na(End))
  return(cnv)
}


#' Build CNV plotly from CNV file path
#' @param cnv_path path to CNV tab-delimited file
#' @param selected_chr "All" or single chromosome (character or numeric)
#' @export
cnv_plotly <- function(cnv_path = NULL, selected_chr = "All") {
  # If no file, return baseline
  if (is.null(cnv_path) || !nzchar(cnv_path) || !fs::file_exists(cnv_path)) return(baseline_cnv_plotly())

  cnv <- tryCatch(load_cnv_data(cnv_path), error = function(e) NULL)
  if (is.null(cnv) || nrow(cnv) == 0) return(baseline_cnv_plotly())

  # If a chromosome selection is provided, filter
  if (!identical(as.character(selected_chr), "All")) {
    # Allow numeric or character matching
    chr_sel <- as.character(selected_chr)
    if ("Chr" %in% names(cnv)) cnv <- cnv[as.character(cnv$Chr) == chr_sel, , drop = FALSE]
  }

  if (nrow(cnv) == 0) return(baseline_cnv_plotly())

  # Merge chromosome lengths to compute cumulative positions if available
  chr_len_df <- NULL
  try({ chr_len_df <- chr_lengths() }, silent = TRUE)
  if (!is.null(chr_len_df) && "Chromosome" %in% names(chr_len_df) && "cum_start" %in% names(chr_len_df)) {
    # normalize Chr column for merge
    if (!"Chr" %in% names(cnv) && "Chromosome" %in% names(cnv)) cnv$Chr <- cnv$Chromosome
    chr_len_df <- chr_len_df[, setdiff(names(chr_len_df), "Midpoint")]
    cnv <- merge(cnv, chr_len_df, by.x = "Chr", by.y = "Chromosome", all.x = TRUE)
    
  cnv$cum_position <- (cnv$Midpoint / 1e6) + cnv$cum_start
  } else {
    # Fallback to raw Midpoint in Mb
    cnv$cum_position <- cnv$Midpoint / 1e6
    cnv$cum_start <- 0
  }

  # Size and Type cleanup
  if (!"Size" %in% names(cnv)) cnv$Size <- cnv$End - cnv$Start
  if ("Type" %in% names(cnv)) {
    # Map common tokens
    cnv$Type[cnv$Type == "DEL"] <- "Deletion"
    cnv$Type[cnv$Type == "DUP"] <- "Duplication"
    cnv$Type <- factor(cnv$Type)
  } else {
    cnv$Type <- factor(rep("CNV", nrow(cnv)))
  }

  # Tooltip construction
  make_txt <- function(row) {
    paste0(
      "CNV Type: ", if (!is.null(row$Type)) as.character(row$Type) else "", "<br>",
      "Chromosome: ", if (!is.null(row$Chr)) as.character(row$Chr) else "", "<br>",
      "Start: ", if (!is.null(row$Start)) as.character(row$Start) else "", "<br>",
      "End: ", if (!is.null(row$End)) as.character(row$End) else "", "<br>",
      "Size: ", if (!is.null(row$Size)) as.character(row$Size) else "", "<br>",
      "QC: ", if (!is.null(row$QC)) as.character(row$QC) else "", "<br>",
      "Notes: ", if (!is.null(row$Notes)) as.character(row$Notes) else ""
    )
  }

  cnv$tooltip <- apply(cnv, 1, function(r) make_txt(as.list(r)))

  # Ensure single-level Y factor
  cnv$Y <- factor("CNVs")

  # Defensive status/qc handling
  status_vec <- if ("Status" %in% names(cnv)) as.character(cnv$Status) else rep(NA_character_, nrow(cnv))
  qc_vec <- if ("QC" %in% names(cnv)) as.character(cnv$QC) else rep(NA_character_, nrow(cnv))

  p <- ggplot(cnv, aes(x = cum_position, y = Y, color = Type, fill = Type, text = tooltip, key = ID)) +
    geom_segment(aes(x = (Start / 1e6) + cum_start, xend = (End / 1e6) + cum_start, y = Y, yend = Y), linewidth = 0.5) +
    geom_point(shape = 25, size = ifelse(is.na(status_vec), 2, ifelse(status_vec == "discard", 0.75, ifelse(status_vec %in% c("high_impact", "potential_candidate"), 4, 2))), aes(alpha = ifelse(qc_vec == "Passed", 1, 0.2))) +
    scale_color_manual(values = cnv_colors()) +
    scale_fill_manual(values = cnv_colors()) +
    theme_minimal() +
    labs(x = NULL, y = NULL) +
    theme(
      axis.title.y = element_blank(),
      axis.text.y = element_text(size = 12),
      axis.ticks.y = element_blank()
    )

  ggplotly(p, tooltip = "text")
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
