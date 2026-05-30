#!/usr/bin/env Rscript
# CNV plot helpers
box::use(
  dplyr[filter, mutate],
  fs[file_exists],
  ggplot2,
  magrittr[`%>%`],
  plotly[ggplotly],
  tidyr[separate],
  utils[read.table],
)

box::use(
  app/logic/plot_gds[chr_lengths, normalize_chromosome_values],
)

#' CNV colors
#' @export
cnv_colors <- function() {
  c("Deletion" = "red", "Duplication" = "blue")
}

#' Baseline CNV ggplot
#' @export
baseline_cnv_plot <- function() {
  ggplot2$ggplot(data.frame(Y = factor("CNVs")), ggplot2$aes(x = 0, y = Y)) +
    ggplot2$geom_blank() +
    ggplot2$theme_minimal() +
    ggplot2$labs(x = NULL, y = NULL)
}

#' Convert to plotly
#' @export
baseline_cnv_plotly <- function() {
  baseline_cnv_plot() %>% ggplotly()
}


#' Load CNV tab-delimited file
#' @export
load_cnv_data <- function(cnv_path) {
  if (is.null(cnv_path) || !file_exists(cnv_path)) {
    warning("No CNV file found for the selected sample.") & return(NULL)
  }
  # Open file
  cnv <- read.table(cnv_path, header = FALSE, sep = "\t", stringsAsFactors = FALSE)
  colnames(cnv) <- c("ID", "Sample.Chr.Start.End.Type", "QC", "Rationale", "Notes", "Time", "User")
  cnv <- cnv %>%
    separate(
      Sample.Chr.Start.End.Type,
      into = c("Sample", "Chr", "Start", "End", "Type"),
      sep = "\\.",
      extra = "merge"
    ) %>%
    mutate(
      Start = as.numeric(Start),
      End = as.numeric(End),
      Midpoint = (Start + End) / 2,
      Size = End - Start
    ) %>%
    filter(!is.na(Start) & !is.na(End))
  if ("Chr" %in% names(cnv)) {
    cnv$Chr <- normalize_chromosome_values(cnv$Chr)
  }
  cnv
}


#' Build CNV plotly from CNV file path
#' @param cnv_path path to CNV tab-delimited file
#' @param selected_chr "All" or single chromosome (character or numeric)
#' @param variant_states optional named list or data.frame with per-variant annotations
#' @export
cnv_plotly <- function(cnv_path = NULL, selected_chr = "All", variant_states = NULL, show_failed_qc = FALSE) {
  if (!is.null(selected_chr) && !identical(selected_chr, "All")) {
    selected_chr <- normalize_chromosome_values(selected_chr)[1]
  }

  # If no file, return baseline
  if (is.null(cnv_path) || !nzchar(cnv_path) || !file_exists(cnv_path)) {
    return(baseline_cnv_plotly())
  }

  cnv <- tryCatch(load_cnv_data(cnv_path), error = function(e) NULL)
  if (is.null(cnv) || nrow(cnv) == 0) {
    return(baseline_cnv_plotly())
  }

  # If a chromosome selection is provided, filter
  if (!identical(as.character(selected_chr), "All")) {
    # Allow numeric or character matching
    chr_sel <- as.character(selected_chr)
    if ("Chr" %in% names(cnv)) cnv <- cnv[as.character(cnv$Chr) == chr_sel, , drop = FALSE]
  }

  # Optionally drop variants that failed QC unless requested
  if (!is.null(show_failed_qc) && identical(as.logical(show_failed_qc), FALSE)) {
    if ("QC" %in% names(cnv)) cnv <- cnv[as.character(cnv$QC) == "Passed", , drop = FALSE]
  }

  if (nrow(cnv) == 0) {
    return(baseline_cnv_plotly())
  }
  # Merge chromosome lengths to compute cumulative positions if available
  chr_len_df <- NULL
  try(
    {
      chr_len_df <- chr_lengths()
    },
    silent = TRUE
  )
  if (!is.null(chr_len_df) && "Chromosome" %in% names(chr_len_df) && "cum_start" %in% names(chr_len_df)) {
    # normalize Chr column for merge
    if (!"Chr" %in% names(cnv) && "Chromosome" %in% names(cnv)) cnv$Chr <- cnv$Chromosome
    chr_len_df <- chr_len_df[, setdiff(names(chr_len_df), "Midpoint")]
    cnv <- merge(cnv, chr_len_df, by.x = "Chr", by.y = "Chromosome", all.x = TRUE)

    # Use cumulative genome positions only when viewing the whole genome.
    # For a single-chromosome selection, reset cum_start so plotted coordinates are per-chromosome Mb.
    if (identical(as.character(selected_chr), "All")) {
      cnv$cum_start[is.na(cnv$cum_start)] <- 0
      cnv$cum_position <- (cnv$Midpoint / 1e6) + cnv$cum_start
    } else {
      cnv$cum_start <- 0
      cnv$cum_position <- cnv$Midpoint / 1e6
    }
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
  # Initialize Status column if it doesn't exist (required for variant_states assignment)
  if (!("Status" %in% names(cnv))) {
    cnv$Status <- NA_character_
  }
  # default per-row visual attributes
  cnv$Size <- ifelse(
    is.na(status_vec),
    2,
    ifelse(
      status_vec == "discard",
      0.75,
      ifelse(
        status_vec %in% c("high_impact", "potential_candidate"),
        4,
        2
      )
    )
  )
  cnv$Alpha <- ifelse(qc_vec == "Passed", 1, 0.2)

  # Apply persisted variant_states (accepts list keyed by "CNV_<ID>" or plain ID)
  if (!is.null(variant_states)) {
    if (is.data.frame(variant_states) && "VariantKey" %in% names(variant_states)) {
      vs_list <- split(variant_states, seq_len(nrow(variant_states)))
      named_vs <- list()
      for (r in vs_list) named_vs[[as.character(r$VariantKey)]] <- as.list(r)
      variant_states <- named_vs
    }
    if (is.list(variant_states) && length(variant_states) > 0) {
      for (i in seq_len(nrow(cnv))) {
        id <- as.character(cnv$ID[i])
        k1 <- id
        k2 <- paste0("CNV_", id)
        vst <- NULL
        if (!is.null(variant_states[[k2]])) {
          vst <- variant_states[[k2]]
        } else if (!is.null(variant_states[[k1]])) {
          vst <- variant_states[[k1]]
        }
        if (is.null(vst)) next
        cls <- if (!is.null(vst$class)) vst$class else if (!is.null(vst$Class)) vst$Class else NULL
        if (!is.null(cls)) {
          if (cls == "High Impact") {
            cnv$Size[i] <- 4
            cnv$Alpha[i] <- 1
            cnv$Status[i] <- "high_impact"
          } else if (cls == "Potential Candidate") {
            cnv$Size[i] <- 3
            cnv$Status[i] <- "potential_candidate"
          } else if (cls == "Discard") {
            cnv$Size[i] <- 0.75
            cnv$Alpha[i] <- 0.2
            cnv$Status[i] <- "discard"
          }
        }
      }
    }
  }

  p <- ggplot2$ggplot(
    cnv,
    ggplot2$aes(x = cum_position, y = Y, color = Type, fill = Type, text = tooltip, key = ID)
  ) +
    ggplot2$geom_segment(
      ggplot2$aes(
        x = (Start / 1e6) + cum_start,
        xend = (End / 1e6) + cum_start,
        y = Y,
        yend = Y
      ),
      linewidth = 0.5
    ) +
    ggplot2$geom_point(ggplot2$aes(size = Size, alpha = Alpha), shape = 25) +
    ggplot2$scale_color_manual(values = cnv_colors()) +
    ggplot2$scale_fill_manual(values = cnv_colors()) +
    ggplot2$scale_size_identity() +
    ggplot2$scale_alpha_identity() +
    ggplot2$theme_minimal() +
    ggplot2$labs(x = NULL, y = NULL) +
    ggplot2$theme(
      axis.title.y = ggplot2$element_blank(),
      axis.text.y = ggplot2$element_text(size = 12),
      axis.ticks.y = ggplot2$element_blank()
    )

  ggplotly(p, tooltip = "text")
}
