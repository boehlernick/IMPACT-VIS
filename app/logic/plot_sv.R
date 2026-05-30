#!/usr/bin/env Rscript
# SV plot helpers
box::use(
  ggplot2,
  magrittr[`%>%`],
  plotly[ggplotly],
  utils[read.delim],
)

box::use(
  app/logic/plot_gds[chr_lengths, normalize_chromosome_values],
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
  ggplot2$ggplot(
    data.frame(Y = factor(c("Deletion", "Duplication", "Insertion", "Inversion", "Translocation"))),
    ggplot2$aes(x = 0, y = Y)
  ) +
    ggplot2$geom_blank() +
    ggplot2$theme_minimal() +
    ggplot2$labs(x = NULL, y = NULL)
}

#' Convert to plotly
#' @export
baseline_sv_plotly <- function() {
  baseline_sv_plot() %>% ggplotly()
}


#' Load SV tab-delimited file (expects header)
#' @export
load_sv_data <- function(sv_path) {
  if (is.null(sv_path) || !file.exists(sv_path)) {
    return(NULL)
  }
  df <- tryCatch(read.delim(sv_path, stringsAsFactors = FALSE, check.names = FALSE), error = function(e) NULL)
  if (is.null(df) || nrow(df) == 0) {
    return(NULL)
  }
  # Attempt to normalise column names we expect (AnnotSV headers)
  if ("SV_chrom" %in% names(df)) {
    df$Chr <- as.character(df$SV_chrom)
  } else if ("sv_chrom" %in% names(df)) {
    df$Chr <- as.character(df$sv_chrom)
  }
  if ("SV_start" %in% names(df)) {
    df$Start <- suppressWarnings(as.numeric(df$SV_start))
  } else if ("sv_start" %in% names(df)) {
    df$Start <- suppressWarnings(as.numeric(df$sv_start))
  }
  if ("SV_end" %in% names(df)) {
    df$End <- suppressWarnings(as.numeric(df$SV_end))
  } else if ("sv_end" %in% names(df)) {
    df$End <- suppressWarnings(as.numeric(df$sv_end))
  }
  if ("SV_length" %in% names(df)) {
    df$SV_length <- suppressWarnings(as.numeric(df$SV_length))
  } else if ("sv_length" %in% names(df)) {
    df$SV_length <- suppressWarnings(as.numeric(df$sv_length))
  }
  if ("SV_type" %in% names(df)) {
    df$Type <- as.character(df$SV_type)
  } else if ("sv_type" %in% names(df)) {
    df$Type <- as.character(df$sv_type)
  }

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
  if ("Chr" %in% names(df)) {
    df$Chr <- normalize_chromosome_values(df$Chr)
  }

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
#' @param variant_states optional named list or data.frame with per-variant annotations
#' @param sv_genotype optional character vector of allowed genotypes
#'   (e.g., c("0 / 1","1 / 0","0|1","1|0") or c("1 / 1","1|1"))
#' @export

sv_plotly <- function(
    sv_path = NULL,
    selected_chr = "All",
    variant_states = NULL,
    show_failed_qc = FALSE,
    acmg_filter = NULL,
    sv_genotype = NULL) {
  if (!is.null(selected_chr) && !identical(selected_chr, "All")) {
    selected_chr <- normalize_chromosome_values(selected_chr)[1]
  }

  if (is.null(sv_path) || !nzchar(sv_path) || !file.exists(sv_path)) {
    return(baseline_sv_plotly())
  }

  sv <- tryCatch(load_sv_data(sv_path), error = function(e) NULL)
  if (is.null(sv) || nrow(sv) == 0) {
    return(baseline_sv_plotly())
  }

  # Filter by chr if requested
  if (!identical(as.character(selected_chr), "All") && "Chr" %in% names(sv)) {
    sv <- sv[as.character(sv$Chr) == as.character(selected_chr), , drop = FALSE]
  }
  # Drop variants that failed IMPACT QC unless requested
  if (!is.null(show_failed_qc) && identical(as.logical(show_failed_qc), FALSE)) {
    if ("READ_SUPPORT_FILTERING" %in% names(sv)) {
      sv <- sv[
        as.character(sv$READ_SUPPORT_FILTERING) == "PASSED",
        ,
        drop = FALSE
      ]
    }
  }

  # --- ACMG FILTER (SV-ONLY) ----------------------------------------------- #
  # Accepts values in {"5","4","3","2","1","NA"}; robust to numeric/char in file
  if (!is.null(acmg_filter) && length(acmg_filter) > 0 && "ACMG_class" %in% names(sv)) {
    acmg_filter <- as.character(acmg_filter)
    acmg_in_row <- ifelse(is.na(sv$ACMG_class), "NA", as.character(sv$ACMG_class))
    sv <- sv[acmg_in_row %in% acmg_filter, , drop = FALSE]
  }
  if (nrow(sv) == 0) {
    return(baseline_sv_plotly())
  }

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
    sv$cum_mid_position <- sv$cum_start_position + ((sv$cum_end_position - sv$cum_start_position)  /  2)
  } else {
    # Single-chromosome view: positions are local to the chromosome (no offset)
    sv$cum_start_position <- (sv$Start / 1e6)
    sv$cum_end_position <- (sv$End / 1e6)
    sv$cum_mid_position <- (sv$Midpoint / 1e6)
  }


  # Set status vector
  sv$Status <- if ("Status" %in% names(sv)) as.character(sv$Status) else rep(NA_character_, nrow(sv))
  # Default sizing and alpha
  sv$Size <- ifelse(
    !is.na(sv$Status) & sv$Status == "discard",
    0.75,
    ifelse(
      !is.na(sv$Status) & sv$Status %in% c("high_impact", "potential_candidate"),
      4,
      1.5
    )
  )

  # Apply any persisted variant_states overrides (accepts list keyed by AnnotSV_ID or "SV_<AnnotSV_ID>")
  if (!is.null(variant_states)) {
    # Normalize data.frame -> named list
    if (is.data.frame(variant_states) && "AnnotSV_ID" %in% names(variant_states)) {
      vs_list <- split(variant_states, seq_len(nrow(variant_states)))
      named_vs <- list()
      for (r in vs_list) named_vs[[as.character(r$AnnotSV_ID)]] <- as.list(r)
      variant_states <- named_vs
    }
    if (is.list(variant_states) && length(variant_states) > 0) {
      for (i in seq_len(nrow(sv))) {
        aid <- as.character(sv$AnnotSV_ID[i])
        k1 <- aid
        k2 <- paste0("SV_", aid)
        vst <- NULL
        if (!is.null(variant_states[[k1]])) {
          vst <- variant_states[[k1]]
        } else if (!is.null(variant_states[[k2]])) {
          vst <- variant_states[[k2]]
        }
        if (is.null(vst)) next
        cls <- if (!is.null(vst$class)) vst$class else if (!is.null(vst$Class)) vst$Class else NULL
        if (!is.null(cls)) {
          if (cls == "High Impact") {
            sv$Size[i] <- 4
            sv$Status[i] <- "high_impact"
            sv$Alpha[i] <- 1
          } else if (cls == "Potential Candidate") {
            sv$Size[i] <- 3
            sv$Status[i] <- "potential_candidate"
          } else if (cls == "Discard") {
            sv$Size[i] <- 0.75
            sv$Status[i] <- "discard"
            sv$Alpha[i] <- 0.2
          }
        }
      }
    }
  }
  # genotype-based shapes: use simple mapping if Genotype column present

  # Determine which column to use for genotype (first sample after FORMAT)
  format_idx <- match("FORMAT", names(sv))
  gt_col_name <- if (!is.na(format_idx) && format_idx < ncol(sv)) names(sv)[format_idx + 1L] else NULL
  has_gt_col <- !is.null(gt_col_name)
  has_genotype <- "Genotype" %in% names(sv)

  if (has_gt_col) {
    sv <- sv %>%
      dplyr::mutate(
        Genotype = sub(":.*", "", as.character(.data[[gt_col_name]])),
        Genotype = gsub("\\|", " / ", Genotype),
        Shape    = dplyr::if_else(!is.na(Genotype) & Genotype == "1 / 1", "diamond", "circle")
      )
  } else if (has_genotype) {
    sv <- sv %>%
      dplyr::mutate(
        Genotype = sub(":.*", "", as.character(.data[["Genotype"]])),
        Genotype = gsub("\\|", " / ", Genotype),
        Shape    = dplyr::if_else(!is.na(Genotype) & Genotype == "1 / 1", "diamond", "circle")
      )
  } else {
    sv$Genotype <- NA_character_
    sv$Shape <- "circle"
  }

  # SV Genotype Filter
  # When user provides filter, normalize phased/unphased and filter rows
  if (!is.null(sv_genotype) && length(sv_genotype) > 0L && "Genotype" %in% names(sv)) {
    allowed <- gsub("\\|", " / ", as.character(sv_genotype))
    sv <- sv[!is.na(sv$Genotype) & gsub("\\|", " / ", sv$Genotype) %in% allowed, , drop = FALSE]
  }
  if (nrow(sv) == 0) {
    return(baseline_sv_plotly())
  }

  # Tooltip
  make_txt <- function(row) {
    gene_names <- if (!is.null(row$Gene_name)) {
      unlist(strsplit(as.character(row$Gene_name), ";"))
    } else {
      character(0)
    }
    gene_info <- if (length(gene_names) == 0) {
      ""
    } else if (length(gene_names) < 5) {
      paste0("Genes: ", paste(gene_names, collapse = ", "))
    } else {
      paste0("Gene count: ", length(gene_names))
    }
    paste0(
      "SV Type: ", if (!is.null(row$Type)) as.character(row$Type) else "", "<br>",
      "Chromosome: ", if (!is.null(row$Chr)) as.character(row$Chr) else "", "<br>",
      "Start: ", if (!is.null(row$Start)) as.character(row$Start) else "", "<br>",
      "End: ", if (!is.null(row$End)) as.character(row$End) else "", "<br>",
      "Length: ", if (!is.null(row$SV_length)) as.character(row$SV_length) else "", "<br>",
      "Genotype: ", if (!is.null(row$Genotype)) as.character(row$Genotype) else "", "<br>",
      "IMPACT QC: ", if (!is.null(row$READ_SUPPORT_FILTERING)) as.character(row$READ_SUPPORT_FILTERING) else "", "<br>",
      "AnnotSV_ID: ", if (!is.null(row$AnnotSV_ID)) as.character(row$AnnotSV_ID) else "", "<br>",
      "AnnotSV Score: ",
      if (!is.null(row$AnnotSV_ranking_score)) as.character(row$AnnotSV_ranking_score) else "",
      "<br>",
      "ACMG Class: ", if (!is.null(row$ACMG_class)) as.character(row$ACMG_class) else "", "<br>",
      gene_info
    )
  }

  sv$tooltip <- apply(sv, 1, function(r) make_txt(as.list(r)))

  # Y factor
  sv$Y <- factor(sv$Type, levels = c("Deletion", "Duplication", "Insertion", "Inversion", "Translocation"))

  p <- ggplot2$ggplot(
    sv,
    ggplot2$aes(
      x = cum_mid_position, y = Y, color = Type, text = tooltip,
      key = as.character(AnnotSV_ID)
    )
  ) +
    ggplot2$geom_segment(
      ggplot2$aes(
        x = cum_start_position, xend = cum_end_position, y = Y, yend = Y
      ),
      linewidth = 0.5
    ) +
    # Use per-row Size and Alpha so individual variant classifications only affect that variant
    ggplot2$geom_point(ggplot2$aes(shape = Shape, size = Size, alpha = Alpha)) +
    ggplot2$scale_color_manual(values = sv_colors()) +
    ggplot2$scale_shape_manual(values = c(circle = 16, diamond = 18)) +
    ggplot2$scale_size_identity() +
    ggplot2$scale_alpha_identity() +
    ggplot2$scale_y_discrete(drop = FALSE) +
    ggplot2$theme_minimal() +
    ggplot2$labs(x = NULL, y = NULL) +
    ggplot2$theme(
      axis.title.y = ggplot2$element_blank(),
      axis.text.y = ggplot2$element_text(size = 12),
      axis.ticks.y = ggplot2$element_blank()
    )

  ggplotly(p, tooltip = "text")
}
