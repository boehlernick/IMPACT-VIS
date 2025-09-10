#!/usr/bin/env Rscript
# SV plot helpers
box::use(
  ggplot2[ggplot, aes, geom_blank, theme_minimal, labs, geom_segment, geom_point, scale_color_manual, scale_shape_manual, theme, element_text, element_blank, scale_y_discrete, scale_size_identity, scale_alpha_identity],
  plotly[ggplotly],
  dplyr[`%>%`, mutate], 
  rlang[.data],
  utils[read.delim],
)

box::use(
  app/logic/plot_gds[chr_lengths],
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
  baseline_sv_plot() |> ggplotly()
}


#' Load SV tab-delimited file (expects header)
#' @export
load_sv_data <- function(sv_path) {
  if (is.null(sv_path) || !file.exists(sv_path)) return(NULL)
  df <- tryCatch(read.delim(sv_path, stringsAsFactors = FALSE, check.names = FALSE), error = function(e) NULL)
  if (is.null(df) || nrow(df) == 0) return(NULL)
  # Attempt to normalise column names we expect (AnnotSV headers)
  if ("SV_chrom" %in% names(df)) df$Chr <- as.character(df$SV_chrom) else if ("sv_chrom" %in% names(df)) df$Chr <- as.character(df$sv_chrom)
  if ("SV_start" %in% names(df)) df$Start <- suppressWarnings(as.numeric(df$SV_start)) else if ("sv_start" %in% names(df)) df$Start <- suppressWarnings(as.numeric(df$sv_start))
  if ("SV_end" %in% names(df)) df$End <- suppressWarnings(as.numeric(df$SV_end)) else if ("sv_end" %in% names(df)) df$End <- suppressWarnings(as.numeric(df$sv_end))
  if ("SV_length" %in% names(df)) df$SV_length <- suppressWarnings(as.numeric(df$SV_length)) else if ("sv_length" %in% names(df)) df$SV_length <- suppressWarnings(as.numeric(df$sv_length))
  if ("SV_type" %in% names(df)) df$Type <- as.character(df$SV_type) else if ("sv_type" %in% names(df)) df$Type <- as.character(df$sv_type)

  # Common fallbacks and normalization
  if ("AnnotSV_ID" %in% names(df)) {
    df$AnnotSV_ID <- as.character(df$AnnotSV_ID)
  } else if ("ID" %in% names(df)) {
    df$AnnotSV_ID <- as.character(df$ID)
  } else {
    df$AnnotSV_ID <- as.character(seq_len(nrow(df)))
  }

  if ("Gene_name" %in% names(df)) {
    df$Gene_name <- as.character(df$Gene_name)
  } else if ("Gene" %in% names(df)) {
    df$Gene_name <- as.character(df$Gene)
  } else {
    df$Gene_name <- rep("", nrow(df))
  }

  if ("Chromosome" %in% names(df) && !"Chr" %in% names(df)) df$Chr <- as.character(df$Chromosome)

  # Compute simple derived fields
  if ("Start" %in% names(df) && "End" %in% names(df)) {
    df$Midpoint <- (df$Start + df$End) / 2
    df$SV_length <- df$End - df$Start
  }

  # Normalize chromosome strings (remove 'chr' prefix)
  if ("Chr" %in% names(df)) df$Chr <- sub("^chr", "", as.character(df$Chr), ignore.case = TRUE)

  # Alpha for READ_SUPPORT_FILTERING
  if ("READ_SUPPORT_FILTERING" %in% names(df)) {
    df$Alpha <- ifelse(as.character(df$READ_SUPPORT_FILTERING) == "PASSED", 1, 0.2)
  } else {
    df$Alpha <- 1
  }

  df
}


#' Build SV plotly from SV file path
#' @param sv_path path to SV TSV file
#' @param selected_chr "All" or single chromosome
#' @export
sv_plotly <- function(sv_path = NULL, selected_chr = "All") {
  if (is.null(sv_path) || !nzchar(sv_path) || !file.exists(sv_path)) return(baseline_sv_plotly())

  sv <- tryCatch(load_sv_data(sv_path), error = function(e) NULL)
  if (is.null(sv) || nrow(sv) == 0) return(baseline_sv_plotly())

  # Filter by chr if requested
  if (!identical(as.character(selected_chr), "All") && "Chr" %in% names(sv)) {
    sv <- sv[as.character(sv$Chr) == as.character(selected_chr), , drop = FALSE]
  }
  if (nrow(sv) == 0) return(baseline_sv_plotly())
  # Map types
  if ("Type" %in% names(sv)) {
    sv$Type[sv$Type == "DEL"] <- "Deletion"
    sv$Type[sv$Type == "DUP"] <- "Duplication"
    sv$Type[sv$Type == "INS"] <- "Insertion"
    sv$Type[sv$Type == "INV"] <- "Inversion"
    sv$Type[sv$Type == "TRA"] <- "Translocation"
    sv$Type <- factor(sv$Type, levels = c("Deletion", "Duplication", "Insertion", "Inversion", "Translocation"))
  } else {
    sv$Type <- factor(rep("Other", nrow(sv)))
  }
  
  # Compute x-positions in Mb
  chr_len_df <- tryCatch(chr_lengths(), error = function(e) NULL)

  use_cumulative <- identical(as.character(selected_chr), "All") &&
    !is.null(chr_len_df) &&
    all(c("Chromosome", "cum_start") %in% names(chr_len_df)) &&
    "Chr" %in% names(sv)
  
  if (use_cumulative) {
    # Genome-wide view: add chromosome offsets so all chromosomes share one x-axis
    sv <- merge(sv, chr_len_df, by.x = "Chr", by.y = "Chromosome", all.x = TRUE)
      sv$cum_start_position <- (sv$Start / 1e6) + sv$cum_start
      sv$cum_end_position <- (sv$End / 1e6) + sv$cum_start
      sv$cum_mid_position <- sv$cum_start_position + ((sv$cum_end_position - sv$cum_start_position) / 2)
  } else {
    # Single-chromosome view: positions are local to the chromosome (no offset)
    sv$cum_start_position <- (sv$Start    / 1e6)
    sv$cum_end_position   <- (sv$End      / 1e6)
    sv$cum_mid_position   <- (sv$Midpoint / 1e6)
  }
  

  # Set status vector
  sv$Status <- if ("Status" %in% names(sv)) as.character(sv$Status) else rep(NA_character_, nrow(sv))
  # Sizing logic
  # sv$Size <- ifelse("Status" %in% names(sv) & sv$Status == "discard", 0.75, ifelse("Status" %in% names(sv) & sv$Status %in% c("high_impact", "potential_candidate"), 4, 1.5))
  # genotype-based shapes: use simple mapping if Genotype column present
  
  # Determine which column to use for genotype (first sample after FORMAT)
  format_idx   <- match("FORMAT", names(sv))
  gt_col_name  <- if (!is.na(format_idx) && format_idx < ncol(sv)) names(sv)[format_idx + 1L] else NULL
  has_gt_col   <- !is.null(gt_col_name)
  has_genotype <- "Genotype" %in% names(sv)
  
  if (has_gt_col) {
    sv <- sv %>%
      dplyr::mutate(
        Genotype = sub(":.*", "", as.character(.data[[gt_col_name]])),
        Genotype = gsub("\\|", "/", Genotype),
        Shape    = dplyr::if_else(!is.na(Genotype) & Genotype == "1/1", "diamond", "circle")
      )
  } else if (has_genotype) {
    sv <- sv %>%
      dplyr::mutate(
        Genotype = sub(":.*", "", as.character(.data[["Genotype"]])),
        Genotype = gsub("\\|", "/", Genotype),
        Shape    = dplyr::if_else(!is.na(Genotype) & Genotype == "1/1", "diamond", "circle")
      )
  } else {
    sv$Genotype <- NA_character_
    sv$Shape    <- "circle"
  }
  

  # Tooltip
  make_txt <- function(row) {
    gene_names <- if (!is.null(row$Gene_name)) {
      unlist(strsplit(as.character(row$Gene_name), ";"))
    } else character(0)
    gene_info <- if (length(gene_names) == 0) "" else if (length(gene_names) < 5) paste0("Genes: ", paste(gene_names, collapse = ", ")) else paste0("Gene count: ", length(gene_names))
    paste0(
      "SV Type: ", if (!is.null(row$Type)) as.character(row$Type) else "", "<br>",
      "Chromosome: ", if (!is.null(row$Chr)) as.character(row$Chr) else "", "<br>",
      "Start: ", if (!is.null(row$Start)) as.character(row$Start) else "", "<br>",
      "End: ", if (!is.null(row$End)) as.character(row$End) else "", "<br>",
      "Length: ", if (!is.null(row$SV_length)) as.character(row$SV_length) else "", "<br>",
      "Genotype: ", if (!is.null(row$Genotype)) as.character(row$Genotype) else "", "<br>",
      "IMPACT QC: ", if (!is.null(row$READ_SUPPORT_FILTERING)) as.character(row$READ_SUPPORT_FILTERING) else "", "<br>",
      "AnnotSV_ID: ", if (!is.null(row$AnnotSV_ID)) as.character(row$AnnotSV_ID) else "", "<br>",
      "AnnotSV Score: ", if (!is.null(row$AnnotSV_ranking_score)) as.character(row$AnnotSV_ranking_score) else "", "<br>",
      "ACMG Class: ", if (!is.null(row$ACMG_class)) as.character(row$ACMG_class) else "", "<br>",
      gene_info
    )
  }

  sv$tooltip <- apply(sv, 1, function(r) make_txt(as.list(r)))

  # Y factor
  sv$Y <- factor(sv$Type, levels = c("Deletion", "Duplication", "Insertion", "Inversion", "Translocation"))

  p <- ggplot(sv, aes(x = cum_mid_position, y = Y, color = Type, text = tooltip, key = as.character(AnnotSV_ID))) +
    geom_segment(aes(x = cum_start_position, xend = cum_end_position, y = Y, yend = Y), linewidth = 0.5) +
    geom_point(size = ifelse(sv$Status == "discard", 0.75, ifelse(sv$Status == "high_impact" | sv$Status == "potential_candidate", 4, 1.5)),
              aes(shape = Shape, alpha = ifelse(READ_SUPPORT_FILTERING == "PASSED", 1, 0.2))) +
    scale_color_manual(values = sv_colors()) +
  scale_shape_manual(values = c(circle = 16, diamond = 18)) +
  scale_size_identity() +
  scale_alpha_identity() +
    scale_y_discrete(drop = FALSE) +
    theme_minimal() +
    labs(x = NULL, y = NULL) +
    theme(
      axis.title.y = element_blank(),
      axis.text.y = element_text(size = 12),
      axis.ticks.y = element_blank()
    )

  ggplotly(p, tooltip = "text")
}
