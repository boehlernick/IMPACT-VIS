# ─────────────────────────────────────────────────────────────────────────────
# File: app/view/main_panel.R
# ─────────────────────────────────────────────────────────────────────────────

box::use(
  dplyr[`%>%`],
  ggplot2[aes, element_blank, element_line, element_text, geom_blank, geom_jitter, geom_vline, ggplot, labs, theme, 
          theme_minimal, scale_x_continuous, scale_y_continuous, scale_color_manual],
  plotly[ggplotly, layout, plotlyOutput, renderPlotly, subplot],
  shiny[NS, moduleServer, reactive, req, renderText, renderTable, tableOutput, withProgress, incProgress],
  sf = shiny.fluent,
  utils[head],
)

box::use(
  app/logic/data_manager,
)

#' Main panel UI: shows GDS path, data preview, and combined plot.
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


#' Main panel server: handles data loading and preview for selected sample.
#' @export
server <- function(id, sample_input_data, plot_settings_data = NULL, filters_data = NULL, tooltip_data = NULL) {
  moduleServer(id, function(input, output, session) {
    message("main_panel module called")


    ### MOVE TO sample_input.R ?
    # Extract the entire GDS data frame with hard-coded annotations
    gds_data <- reactive({
      # If no sample selected yet, return NULL so baseline placeholder is shown
      gds_path <- sample_input_data$gds_path()
      if (is.null(gds_path) || !is.character(gds_path) || !nzchar(gds_path)) return(NULL)
      
      # Determine requested number of variants from plot settings (default 1000)
      numVariants <- 1000L
      if (!is.null(plot_settings_data)) {
        nv <- plot_settings_data$numVariants()
        if (!is.null(nv) && !isTRUE(is.na(nv))) numVariants <- nv
      }
      
      
      withProgress(message = 'Loading data...', value = 0, {
        incProgress(0.2)
        # Query filters list and bravo threshold from filters module API if present
        fl_list <- if (!is.null(filters_data) && !is.null(filters_data$active_filters)) filters_data$active_filters() else list()
        bravo_val <- if (!is.null(filters_data) && !is.null(filters_data$bravo_af)) filters_data$bravo_af() else NULL
        result <- data_manager$load_gds_data(gds_path, num_variants = numVariants, filters = fl_list, bravo_thresh = bravo_val)
        incProgress(1)
        result
      })
    })
    


    # Show a preview of the loaded data as a table
    output$data_preview <- renderTable({
      req(gds_data())
      head(gds_data())
    })

    # Display the current GDS file path for debugging
    output$gds_path_text <- renderText({
      req(sample_input_data)
      paste0("Current GDS path: ", sample_input_data$gds_path())
    })

    # Static color and chromosome info (should be moved to logic module)
    tier_colors <- c("1" = "blue", "2" = "orange", "3" = "purple", "4" = "brown")
    cnv_colors <- c("Deletion" = "red", "Duplication" = "blue")
    sv_colors <- c("Deletion" = "red", "Duplication" = "blue", "Insertion" = "purple",
                   "Inversion" = "orange", "Translocation" = "gold", "Other" = "grey")
  # Keep color palettes available; call invisible() so linters don't flag them as unused
  invisible(tier_colors); invisible(cnv_colors); invisible(sv_colors)
    chr_lengths <- data.frame(
      Chromosome = as.character(1:22),
      Length = c(248.96, 242.19, 198.30, 190.21, 181.54, 170.81, 159.35, 145.14, 138.39, 133.80,
                 135.09, 133.28, 114.36, 107.04, 101.99, 90.34, 83.26, 80.37, 58.62, 64.44,
                 46.71, 50.82)
    )
      chr_lengths$cum_length <- cumsum(chr_lengths$Length)
      chr_lengths$cum_start <- c(0, head(chr_lengths$cum_length, -1))
      chr_lengths$Midpoint <- chr_lengths$cum_start + (chr_lengths$Length / 2)
      midpoints_df <- data.frame(
        Chromosome = chr_lengths$Chromosome,
        Midpoint = chr_lengths$Midpoint
      )
      invisible(midpoints_df)

    ### MOVE TO VIEW MODULE ###

    # Create a baseline p_genome plot (no title)
    baseline_gds_plot <- function(chr_lengths, selected_chr) {
      ggplot(data.frame(cum_position = numeric(), IMPACT_Score = numeric())) +
        geom_blank(aes(x = 0, y = 0)) +
        theme_minimal() +
        labs(x = "Chromosome", y = "IMPACT Score") +
        scale_y_continuous(limits = c(0, 100)) +
        theme(panel.grid = element_blank(), legend.position = "none",
              axis.line = element_line(color = "black")) +
        if (identical(selected_chr, "All")) {
          scale_x_continuous(breaks = chr_lengths$cum_start + chr_lengths$Length / 2,
                             labels = chr_lengths$Chromosome,
                             limits = c(0, max(chr_lengths$cum_length)))
        } else {
          scale_x_continuous(name = "Position (Mb)",
                             limits = c(0, max(chr_lengths$Length)))
        }
    }
    
    # Create a baseline svData plot
    baseline_sv_plot <- ggplot(data.frame(
      Y = factor(c("Deletion", "Duplication", "Insertion", "Inversion", "Translocation"))), aes(x = 0, y = Y)) +
      geom_blank() +
      theme_minimal() +
      labs(x = NULL, y = NULL) +
      theme(
        axis.title.y = element_blank(), # Remove Y-axis title
        axis.text.y = element_text(size = 12), # Adjust Y-axis text size
        axis.ticks.y = element_blank() # Remove Y-axis ticks
      )
    
    # Create a baseline cnvData plot
    baseline_cnv_plot <- ggplot(data.frame(Y = factor("CNVs")), aes(x = 0, y = Y)) +
      geom_blank() +
      theme_minimal() +
      labs(x = NULL, y = NULL) +
      theme(
        axis.title.y = element_blank(), # Remove Y-axis title
        axis.text.y = element_text(size = 12), # Adjust Y-axis text size
        axis.ticks.y = element_blank() # Remove Y-axis ticks
      )
    
    # Reactive selected chromosome and dynamic y-axis from plot settings
    selected_chr <- reactive({ if (is.null(plot_settings_data)) "All" else plot_settings_data$chromosome() })
    dynamic_y <- reactive({ if (is.null(plot_settings_data)) FALSE else plot_settings_data$dynamic_y_axis() })
    jitter_h <- reactive({ if (is.null(plot_settings_data)) 0.5 else plot_settings_data$jitter_height() })

  # Make gds_plot; will be updated reactively below
    gds_plot <- reactive({
      # Use placeholder baseline if no data loaded yet
      df <- gds_data()
      if (is.null(df) || nrow(df) == 0) {
        p <- baseline_gds_plot(chr_lengths, selected_chr())
        return(ggplotly(p) %>% layout(yaxis = list(range = c(0, 100))))
      }

      # Filter by chromosome if requested (safe checks for NULL / length-0)
      sel <- selected_chr()
      if (is.null(sel) || length(sel) == 0 || identical(sel, "All")) {
        df_plot <- df
      } else {
        df_plot <- df[df$Chromosome == as.character(sel), , drop = FALSE]
      }

      # If no rows after filtering, show baseline
      if (nrow(df_plot) == 0) {
        p <- baseline_gds_plot(chr_lengths, selected_chr())
        return(ggplotly(p) %>% layout(yaxis = list(range = c(0, 100))))
      }

      # Prepare X variable in Mb and cumulative positions for 'All'
      # Convert Position to Mb if numeric
      pos_mb <- as.numeric(df_plot$Position) / 1e6
      if (all(is.na(pos_mb))) pos_mb <- rep(NA_real_, nrow(df_plot))

      if (is.null(sel) || length(sel) == 0 || identical(sel, "All")) {
        # compute cumulative start offsets (in Mb) for each chromosome
  offsets <- chr_lengths$cum_start
  names(offsets) <- chr_lengths$Chromosome
        # if any chromosome not in offsets, coerce to NA
        chromosomes <- as.character(df_plot$Chromosome)
        cum_pos <- pos_mb + as.numeric(offsets[chromosomes])
        xvar <- cum_pos
      } else {
        xvar <- pos_mb
      }

      # Determine y-axis limits
      if (dynamic_y()) {
        # use the data-driven min/max (do not force lower bound to 0)
        y_min <- floor(min(df_plot$IMPACT_Score, na.rm = TRUE))
        y_max <- ceiling(max(df_plot$IMPACT_Score, na.rm = TRUE))
      } else {
        y_min <- 0; y_max <- 100
      }
      # Build a simple jitter plot for IMPACT Score vs X (Mb or cumulative Mb)
      df_plot2 <- df_plot
      df_plot2$X <- xvar
      # Ensure Tier is a factor for coloring
      df_plot2$Tier <- as.factor(df_plot2$Tier)

      # Build hover text based on tooltip selection API (if provided)
  tooltip_fields <- if (!is.null(tooltip_data) && !is.null(tooltip_data$selected)) tooltip_data$selected() else c("VarInfo", "Genes", "Chromosome", "Position", "IMPACT Score", "ClinVar", "REF", "ALT", "Bravo AF")

      # Map friendly labels to dataframe column names
      label_map <- list(
        "VarInfo" = "VarInfo",
        "Genes" = "Genes",
        "Chromosome" = "Chromosome",
        "Position" = "Position",
        "IMPACT Score" = "IMPACT_Score",
        "IMPACT Calculation" = "IMPACT_Calc",
        "ClinVar" = "ClinVar",
        # REF/ALT columns are provided by data_manager from dosage
        "REF" = "REF",
        "ALT" = "ALT",
        "Bravo AF" = "Bravo_AF",
        "ALoFT Prediction" = "ALoFT_Prediction",
        "ALoFT Score" = "ALoFT_Score"
      )

      make_hover_text <- function(row) {
        parts <- vapply(tooltip_fields, FUN.VALUE = "", FUN = function(lbl) {
          col <- label_map[[lbl]]
          if (is.null(col) || !(col %in% names(row))) return("")
          val <- row[[col]]
          if (is.null(val) || is.na(val) || identical(val, "")) val <- "NA"
          paste0(lbl, ": ", as.character(val))
        })
        # remove empty parts and join with <br> for html tooltip
        parts <- parts[parts != ""]
        if (length(parts) == 0) return("")
        paste(parts, collapse = "<br>")
      }

      df_plot2$hover_text <- apply(df_plot2, 1, make_hover_text)

      p <- ggplot(df_plot2, aes(x = X, y = IMPACT_Score, color = Tier, text = hover_text)) +
        geom_jitter(height = jitter_h(), width = 0, size = 1, alpha = 0.9) +
        theme_minimal() +
        labs(x = if (identical(sel, "All")) "Chromosome" else "Position (Mb)",
             y = "IMPACT Score") +
        theme(panel.grid = element_blank(), legend.position = "right",
              axis.line = element_line(color = "black")) +
        scale_y_continuous(limits = c(y_min, y_max)) +
        scale_color_manual(values = tier_colors)

      # Add chromosome boundary lines only for 'All' view
      if (identical(sel, "All")) {
        vlines <- chr_lengths$cum_start[-1]
        p <- p + geom_vline(xintercept = vlines, linetype = "dotted", color = "lightgray")
        # set x axis breaks/labels to chromosome midpoints
        p <- p + scale_x_continuous(breaks = chr_lengths$cum_start + chr_lengths$Length / 2,
                                    labels = chr_lengths$Chromosome,
                                    limits = c(0, max(chr_lengths$cum_length)))
      } else {
        # single chromosome: set limits to that chromosome length (in Mb) and label ticks
        chr_len <- chr_lengths$Length[chr_lengths$Chromosome == as.character(sel)]
        if (length(chr_len) == 1 && !is.na(chr_len)) {
          p <- p + scale_x_continuous(limits = c(0, chr_len),
                                      labels = function(x) paste0(round(x, 2), " Mb"))
        } else {
          # fallback: keep default continuous axis with Mb labels
          p <- p + scale_x_continuous(labels = function(x) paste0(round(x, 2), " Mb"))
        }
      }

  # Convert to plotly and ensure tooltip uses our text field (hoverinfo)
  pltly <- ggplotly(p, tooltip = "text")

  # Return the plotly trace; final layout (including chromosome boundary shapes)
  # will be applied to the combined subplot so shapes don't affect autoscaling
  pltly %>% layout(yaxis = list(range = c(y_min, y_max)))
    })
    
    # Make gds_plot with only the baseline placeholder plot
    cnv_plot <- ggplotly(baseline_cnv_plot)
    
    # Make gds_plot with only the baseline placeholder plot
    sv_plot <- ggplotly(baseline_sv_plot)
    
    # Create a subplot from the three reactive plotly objects using subplot and shareX
    # Compose subplot and apply reactive layout based on plot settings
    p_combined_base <- reactive({
      subplot(
        sv_plot,
        cnv_plot,
        gds_plot(),
        nrows = 3,
        shareX = TRUE,
        titleY = TRUE,
        heights = c(0.2, 0.1, 0.7)
      )
    })

    p_combined <- reactive({
      pc <- p_combined_base()
      sel_chr <- if (is.null(plot_settings_data)) "All" else plot_settings_data$chromosome()
      dyn_y <- if (is.null(plot_settings_data)) FALSE else plot_settings_data$dynamic_y_axis()

      # Compute y-range from current gds_data so shapes can be drawn to span plotted range
      df_current <- gds_data()
      if (!is.null(df_current) && nrow(df_current) > 0) {
        if (identical(sel_chr, "All")) df_plot_for_range <- df_current else df_plot_for_range <- df_current[df_current$Chromosome == sel_chr, , drop = FALSE]
      } else {
        df_plot_for_range <- NULL
      }
      if (!is.null(df_plot_for_range) && nrow(df_plot_for_range) > 0 && dyn_y) {
        # data-driven dynamic range (do not force lower bound to 0)
        y_min <- floor(min(df_plot_for_range$IMPACT_Score, na.rm = TRUE))
        y_max <- ceiling(max(df_plot_for_range$IMPACT_Score, na.rm = TRUE))
      } else {
        y_min <- 0; y_max <- 100
      }

      xaxis_list <- if (identical(sel_chr, "All")) {
        list(
          title = "Chromosome",
          tickvals = chr_lengths$cum_start + chr_lengths$Length / 2,
          ticktext = chr_lengths$Chromosome,
          tickmode = "array",
          range = c(0, max(chr_lengths$cum_length))
        )
      } else {
        list(title = "Position (Mb)")
      }

      # Force explicit range for yaxis3 (bottom subplot) derived from computed y_min/y_max
      yaxis3_list <- list(
        title = "IMPACT Score",
        autorange = FALSE,
        range = c(y_min, y_max),
        tickmode = "auto",
        nticks = 10
      )

      pc <- pc %>% layout(xaxis = xaxis_list, yaxis3 = yaxis3_list)

      # If viewing 'All', add 21 chromosome boundary vertical dashed line shapes to the
      # combined subplot bottom panel. Shapes reference y3 and explicit y-range so they
      # don't change autoscaling.
      if (identical(sel_chr, "All")) {
        vlines <- chr_lengths$cum_start[-1]
        shapes <- lapply(vlines, function(xv) {
          list(type = "line", x0 = xv, x1 = xv, xref = "x",
               y0 = y_min, y1 = y_max, yref = "y3",
               line = list(color = "grey50", dash = "dash", width = 0.7))
        })
        pc <- pc %>% layout(shapes = shapes)
      }

      pc
    })

    # Use combined_plot in renderPlotly
    output$combinedPlot <- renderPlotly({
      p_combined()
    })

  })
}