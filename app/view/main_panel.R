# ─────────────────────────────────────────────────────────────────────────────
# File: app/view/main_panel.R
# Purpose: Reactive main panel that shows a baseline genome plot until
#          GDS data are available, then renders a data-driven genome plot.
# Rhino-compatible module with defensive programming and clear comments.
# ─────────────────────────────────────────────────────────────────────────────

box::use(
  dplyr[`%>%`],
  ggplot2[
    aes, element_blank, element_line, element_text, geom_blank, geom_point, geom_vline,
    ggplot, labs, theme, theme_minimal, scale_x_continuous, scale_y_continuous,
    scale_fill_manual, scale_shape_manual, position_jitter
  ],
  plotly[ggplotly, layout, plotlyOutput, renderPlotly, subplot],
  SeqArray[seqOpen, seqClose, seqGetData],
  shiny[NS, moduleServer, reactive, req, renderText, renderTable, textOutput, tableOutput,
        withProgress, incProgress, isTruthy],
  sf = shiny.fluent,
  utils[head]
)

box::use(
  app/logic/data_manager,
  app/logic/plot_manager,
)


#' Main panel UI: shows combined plot and (temporary) data preview.
#' @export
ui <- function(id) {
  ns <- NS(id)
    sf$Stack(
      sf$Pivot(
        sf$PivotItem(
          headerText = "Plot", 
          plotlyOutput(ns("combinedPlot"), height = "600px"),
          ),
        sf$PivotItem(
          headerText = "Table", 
          tableOutput(ns("data_preview")) # To be updated to full table
          )
      )
    )



}

#' Main panel server: loads GDS-derived data and renders combined plot.
#' @param id Module id
#' @param sample_input_data A list-like object of reactives supplied by upstream
#'   modules (e.g., sample selector, controls). Expected reactives (all optional):
#'   - gds_path() : character(1) path to selected .gds file
#'   - chromosome(): "All" or a single chromosome label (e.g., "1")
#'   - tooltip_vars(): character() vector of tooltip field labels
#'   - jitter_height(): numeric(1) point jitter height on y-axis
#'   - dynamic_y_axis(): logical(1) whether to autorange y-axis
#'   Any missing reactive will fall back to a sensible default.
#' @export
server <- function(id, sample_input_data) {
  moduleServer(id, function(input, output, session) {
    message("main_panel module started")
    
    # ─────────────────────────────────────────────────────────────────────────
    # Helpers (defensive)
    # ─────────────────────────────────────────────────────────────────────────
    
    # Safely call an upstream reactive by name, returning a default if absent
    get_from_ctx <- function(obj, name, default = NULL) {
      if (!is.null(obj) && !is.null(obj[[name]]) && is.function(obj[[name]])) {
        val <- try(obj[[name]](), silent = TRUE)
        if (!inherits(val, "try-error")) return(val)
      }
      default
    }
    
    # Find the first existing column name (case-insensitive) among candidates,
    # or return NULL if none are found.
    find_colname <- function(df, candidates) {
      if (is.null(df) || !is.data.frame(df)) return(NULL)
      cn <- names(df)
      match_idx <- match(tolower(candidates), tolower(cn))
      match_idx <- match_idx[!is.na(match_idx)]
      if (length(match_idx) == 0) return(NULL)
      cn[match_idx[1]]
    }
    
    # Short logger that won't break the app in production
    log_msg <- function(...) try(message("[main_panel] ", paste0(..., collapse = "")), silent = TRUE)
    
    # ─────────────────────────────────────────────────────────────────────────
    # Static color and chromosome metadata (can be moved to a logic module)
    # ─────────────────────────────────────────────────────────────────────────
    tier_colors <- c("1" = "blue", "2" = "orange", "3" = "purple", "4" = "brown")
    
    chr_lengths <- data.frame(
      Chromosome = as.character(1:22),
      Length = c(248.96, 242.19, 198.30, 190.21, 181.54, 170.81, 159.35, 145.14, 138.39,
                 133.80, 135.09, 133.28, 114.36, 107.04, 101.99, 90.34, 83.26, 80.37,
                 58.62, 64.44, 46.71, 50.82)
    )
    chr_lengths$cum_length <- cumsum(chr_lengths$Length)
    chr_lengths$cum_start  <- c(0, head(chr_lengths$cum_length, -1))
    
    # For x-axis ticks when selected_chr == "All"
    chr_midpoints <- transform(chr_lengths, Midpoint = cum_start + Length / 2)
    
    # ─────────────────────────────────────────────────────────────────────────
    # Baseline (empty) ggplot for the genome panel
    # ─────────────────────────────────────────────────────────────────────────
    baseline_gds_plot <- function(chr_df, selected_chr) {
      g <- ggplot(data.frame(cum_position = numeric(), impact_score = numeric())) +
        geom_blank(aes(x = 0, y = 0)) +
        theme_minimal() +
        labs(x = if (identical(selected_chr, "All")) "Chromosome" else "Position (Mb)",
             y = "IMPACT Score", title = "Whole-Genome IMPACT Plot") +
       # scale_y_continuous(limits = c(0, 100)) +
        theme(
          panel.grid   = element_blank(),
          legend.position = "none",
          axis.line    = element_line(color = "black"),
          plot.title   = element_text(hjust = 0.5)
        )
      
      if (identical(selected_chr, "All")) {
        g + scale_x_continuous(
          breaks = chr_df$cum_start + chr_df$Length / 2,
          labels = chr_df$Chromosome,
          limits = c(0, max(chr_df$cum_length))
        )
      } else {
        g + scale_x_continuous(limits = c(0, max(chr_df$Length)))
      }
    }
    
    # ─────────────────────────────────────────────────────────────────────────
    # Tooltip builder (tolerant to missing columns)
    # ─────────────────────────────────────────────────────────────────────────
    create_tooltip <- function(row, vars) {
      if (is.null(vars) || length(vars) == 0) return("")
      one <- function(var) {
        key <- switch(var,
                      "IMPACT Calculation" = "impact_calc",
                      "IMPACT Score"       = "impact_score",
                      "Bravo AF"           = "bravo_af",
                      "ALoFT Prediction"   = "aloft_prediction",
                      "ALoFT Score"        = "aloft_score",
                      var
        )
        val <- try(row[[key]], silent = TRUE)
        if (inherits(val, "try-error") || is.null(val)) val <- NA
        # Pretty-print simple numerics
        if (is.numeric(val) && length(val) == 1) {
          val <- format(val, scientific = FALSE, trim = TRUE)
        }
        paste(var, val, sep = ": ")
      }
      paste(vapply(vars, one, character(1)), collapse = "<br>")
    }
    
    # ─────────────────────────────────────────────────────────────────────────
    # Data plumbing
    # ─────────────────────────────────────────────────────────────────────────
    # Helper logger
    log_msg <- function(...) try(message("[main_panel] ", paste0(..., collapse = "")), silent = TRUE)
    
    ### MOVE TO sample_input.R ?
    # Extract the entire GDS data frame
    gds_data <- reactive({
      gds_path <- sample_input_data$gds_path()
      req(is.character(gds_path), length(gds_path) == 1, nzchar(gds_path))
      withProgress(message = 'Loading data...', value = 0, {
        incProgress(0.2)
        result <- data_manager$load_gds_data(gds_path)
        
        ### DEBUG
        if (is.data.frame(result)) {
          log_msg("load_gds_data returned a data.frame with ", nrow(result), " rows.")
          if (nrow(result) > 0) {
            log_msg("Column names: ", paste(names(result), collapse=", "))
          } else {
            log_msg("⚠️ data.frame has zero rows.")
          }
        } else {
          log_msg("⚠️ load_gds_data did not return a data.frame. Class: ", paste(class(result), collapse=", "))
        }
        
        incProgress(1)
        result
      })
    })
    
    # Minimal, inline filtering (replace with plot_manager$filter_data if available)
    filtered_data <- reactive({
      df <- try(gds_data(), silent = TRUE)
      if (inherits(df, "try-error") || is.null(df) || !is.data.frame(df) || nrow(df) == 0) {
        log_msg("filtered_data: No rows or invalid data.frame")
        return(NULL)
      }
      
      # Resolve key columns
      chr_col    <- find_colname(df, c("Chromosome", "chr", "CHROM"))
      pos_col    <- find_colname(df, c("Position", "POS"))
      impact_col <- find_colname(df, c("impact_score", "impact_score", "patho_score"))
      
      ### DEBUG
      log_msg("filtered_data: chr_col=", chr_col, " | pos_col=", pos_col, " | impact_col=", impact_col)
      
      if (is.null(chr_col) || is.null(pos_col) || is.null(impact_col)) {
        log_msg("Missing required columns; returning NULL")
        return(NULL)
      }
      
      # Normalize columns
      df$Chromosome   <- as.character(df[[chr_col]])
      df$Position     <- as.numeric(df[[pos_col]])
      df$impact_score <- suppressWarnings(as.numeric(df[[impact_col]]))
      
      ### DEBUG: show chromosome labels before filtering
      log_msg("Unique Chromosome labels (before filter): ", paste(unique(df$Chromosome), collapse=", "))
      
      # Drop non-autosomes
      df <- df[df$Chromosome %in% chr_lengths$Chromosome, , drop = FALSE]
      
      ### DEBUG: how many rows left after filtering
      log_msg("Rows after filtering to autosomes: ", nrow(df))
      
      if (nrow(df) == 0) {
        log_msg("All rows dropped in chromosome filter")
      }
      
      df
    })
    
    # ─────────────────────────────────────────────────────────────────────────
    # Reactive genome plotly (baseline until data are ready)
    # ─────────────────────────────────────────────────────────────────────────
    gds_plotly <- reactive({
      # Upstream controls (defensive defaults)
      # Add default plotting flags if missing
      selected_chr   <- get_from_ctx(sample_input_data, "chromosome",    default = "All")
      tooltip_vars   <- get_from_ctx(sample_input_data, "tooltip_vars",  default = c("IMPACT Score"))
      jitter_height  <- get_from_ctx(sample_input_data, "jitter_height", default = 0)
      num_variants <- get_from_ctx(sample_input_data, "num_variants", default = 1000) ### Not used yet
      dynamic_y_axis <- isTRUE(get_from_ctx(sample_input_data, "dynamic_y_axis", default = TRUE))
      
      df <- try(filtered_data(), silent = TRUE)
      
      # If data are not (yet) available, render a baseline
      if (inherits(df, "try-error") || is.null(df) || !is.data.frame(df) || nrow(df) == 0) {
        base <- baseline_gds_plot(chr_lengths, selected_chr)
        return(ggplotly(base) %>% layout(yaxis = list(range = if (dynamic_y_axis) NULL else c(0, 100))))
      }
      
      # Add default plotting flags if missing
      if (!"High_IMPACT" %in% names(df)) df$High_IMPACT <- FALSE
      if (!"Potential_Candidate" %in% names(df)) df$Potential_Candidate <- FALSE
      if (!"Discard" %in% names(df)) df$Discard <- FALSE
      if (!"Shape" %in% names(df)) df$Shape <- "circle"
      
      # Slice chromosome panel & x-axis reference
      chr_df <- chr_lengths
      if (!identical(selected_chr, "All")) {
        df     <- df[df$Chromosome == as.character(selected_chr), , drop = FALSE]
        chr_df <- chr_df[chr_df$Chromosome == as.character(selected_chr), , drop = FALSE]
      }
      
      # Position in Mb and cumulative genome position for "All"
      df$Position_Mb <- df$Position / 1e6
      chr_df$cum_length <- cumsum(chr_df$Length)
      chr_df$cum_start  <- c(0, head(chr_df$cum_length, -1))
      
      df <- merge(df, chr_df[c("Chromosome", "Length", "cum_start", "cum_length")],
                  by = "Chromosome", all.x = TRUE)
      df$cum_position <- if (identical(selected_chr, "All")) df$Position_Mb + df$cum_start else df$Position_Mb
      
      # Per-row tooltip text (robust to missing fields)
      df$tooltip_text <- apply(df, 1, create_tooltip, vars = tooltip_vars)
      
      # Shapes: ensure only known keys are used
      df$Shape[is.na(df$Shape) | !(df$Shape %in% c("circle", "diamond", "triangle"))] <- "circle"
      
      # Main genome plot
      p <- ggplot(
        df,
        aes(x = cum_position, y = impact_score, text = tooltip_text, customdata = VarInfo)
      ) +
        # Light chromosome boundaries when plotting "All"
        { if (identical(selected_chr, "All")) geom_vline(xintercept = c(0, chr_df$cum_length), linetype = "dotted") } +
        geom_point(
          aes(
            fill = as.factor(Tier),
            shape = Shape,
            stroke = ifelse(High_IMPACT | Potential_Candidate, 0.75, 0)
          ),
          size  = ifelse(df$Discard, 0.75, ifelse(df$High_IMPACT | df$Potential_Candidate, 4, 2)),
          color = ifelse(df$High_IMPACT, "black", ifelse(df$Potential_Candidate, "grey", NA)),
          position = position_jitter(width = 0, height = jitter_height)
        ) +
        scale_fill_manual(values = c(tier_colors), drop = FALSE, name = "Tier") +
        scale_shape_manual(values = c(circle = 21, diamond = 23, triangle = 24), drop = FALSE) +
        theme_minimal() +
        theme(
          panel.grid = element_blank(), legend.position = "none",
          axis.line  = element_line(color = "black"),
          plot.title = element_text(hjust = 0.5)
        ) +
        labs(x = if (identical(selected_chr, "All")) "Chromosome" else "Position (Mb)",
             y = "IMPACT Score", title = "Whole-Genome IMPACT Plot")
      
      # X-axis ticks
      if (identical(selected_chr, "All")) {
        p <- p + scale_x_continuous(
          breaks = chr_df$cum_start + chr_df$Length / 2,
          labels = chr_df$Chromosome,
          limits = c(0, max(chr_df$cum_length))
        )
      } else {
        p <- p + scale_x_continuous(limits = c(0, max(df$Position_Mb, na.rm = TRUE)))
      }
      
      # Y-axis scaling (fixed vs autorange)
      if (dynamic_y_axis) {
        ggplotly(p, tooltip = "text") %>% layout(yaxis = list(autorange = TRUE))
      } else {
        ggplotly(p, tooltip = "text") %>% layout(yaxis = list(range = c(0, 100)))
      }
    })
    
    # ─────────────────────────────────────────────────────────────────────────
    # Baseline placeholders for SV / CNV panels (kept simple here)
    # ─────────────────────────────────────────────────────────────────────────
    baseline_sv_plot <- ggplot(
      data.frame(Y = factor(c("Deletion", "Duplication", "Insertion", "Inversion", "Translocation"))),
      aes(x = 0, y = Y)
    ) +
      geom_blank() +
      theme_minimal() +
      labs(x = NULL, y = NULL) +
      theme(axis.title.y = element_blank(), axis.text.y = element_text(size = 12), axis.ticks.y = element_blank())
    
    baseline_cnv_plot <- ggplot(data.frame(Y = factor("CNVs")), aes(x = 0, y = Y)) +
      geom_blank() + theme_minimal() + labs(x = NULL, y = NULL) +
      theme(axis.title.y = element_blank(), axis.text.y = element_text(size = 12), axis.ticks.y = element_blank())
    
    sv_plotly  <- reactive(ggplotly(baseline_sv_plot))
    cnv_plotly <- reactive(ggplotly(baseline_cnv_plot))
    
    # ─────────────────────────────────────────────────────────────────────────
    # Combined plot (reacts to gds_plotly and upstream controls)
    # ─────────────────────────────────────────────────────────────────────────
    output$combinedPlot <- renderPlotly({
      selected_chr   <- get_from_ctx(sample_input_data, "chromosome", default = "All")
      gds_pl         <- gds_plotly()
      sv_pl          <- sv_plotly()
      cnv_pl         <- cnv_plotly()
      
      p_combined <- subplot(
        sv_pl, cnv_pl, gds_pl,
        nrows = 3, shareX = TRUE, titleY = TRUE, heights = c(0.2, 0.1, 0.7)
      )
      
      # Configure axes for the 3 subplots
      xaxis_cfg <- if (identical(selected_chr, "All")) list(
        title   = "Chromosome",
        tickvals = chr_midpoints$cum_start + chr_midpoints$Length / 2,
        ticktext = chr_midpoints$Chromosome,
        tickmode = "array"
      ) else list(title = "Position (Mb)", tickmode = "auto")
      
      p_combined %>% layout(
        xaxis  = xaxis_cfg,
        yaxis  = list(title = "", ticktext = list("DEL", "DUP", "INS", "INV", "TRA", "NA")),
        yaxis2 = list(title = "", ticktext = list("CNVs"), tickmode = "array"),
        yaxis3 = list(title = "IMPACT Score", tickmode = "auto", nticks = 10)
      )
    })
    
    # ─────────────────────────────────────────────────────────────────────────
    # Temporary data preview (safe head)
    # ─────────────────────────────────────────────────────────────────────────
    output$data_preview <- renderTable({
      df <- try(gds_data(), silent = TRUE)
      if (inherits(df, "try-error") || is.null(df) || !is.data.frame(df) || nrow(df) == 0) return(NULL)
      head(df)
    })
  })
}