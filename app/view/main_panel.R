# ─────────────────────────────────────────────────────────────────────────────
# File: app/view/main_panel.R
# ─────────────────────────────────────────────────────────────────────────────

box::use(
  dplyr[`%>%`],
  ggplot2[aes, element_blank, element_line, element_text, geom_blank, geom_jitter, ggplot, labs, theme, 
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
server <- function(id, sample_input_data, plot_settings_data = NULL) {
  moduleServer(id, function(input, output, session) {
    message("main_panel module called")


    ### MOVE TO sample_input.R ?
    # Extract the entire GDS data frame with hard-coded annotations
    gds_data <- reactive({
      gds_path <- sample_input_data$gds_path()
      req(is.character(gds_path), length(gds_path) == 1, nzchar(gds_path))
      
      # Determine requested number of variants from plot settings (default 1000)
      numVariants <- 1000L
      if (!is.null(plot_settings_data)) {
        nv <- plot_settings_data$numVariants()
        if (!is.null(nv) && !isTRUE(is.na(nv))) numVariants <- nv
      }
      
      
      withProgress(message = 'Loading data...', value = 0, {
        incProgress(0.2)
        result <- data_manager$load_gds_data(gds_path, num_variants = numVariants)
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

    # Create a baseline p_genome plot
    baseline_gds_plot <- function(chr_lengths, selected_chr) {
      ggplot(data.frame(cum_position = numeric(), IMPACT_Score = numeric())) +
        geom_blank(aes(x = 0, y = 0)) +
        theme_minimal() +
        labs(x = "Chromosome", y = "IMPACT Score", title = "Whole-Genome IMPACT Plot") +
        scale_y_continuous(limits = c(0, 100)) +
        theme(panel.grid = element_blank(), legend.position = "none",
              axis.line = element_line(color = "black"),
              plot.title = element_text(hjust = 0.5)) +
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
        y_min <- min(0, floor(min(df_plot$IMPACT_Score, na.rm = TRUE)))
        y_max <- ceiling(max(df_plot$IMPACT_Score, na.rm = TRUE))
      } else {
        y_min <- 0; y_max <- 100
      }
      # Build a simple jitter plot for IMPACT Score vs X (Mb or cumulative Mb)
      df_plot2 <- df_plot
      df_plot2$X <- xvar
      # Ensure Tier is a factor for coloring
      df_plot2$Tier <- as.factor(df_plot2$Tier)

      p <- ggplot(df_plot2, aes(x = X, y = IMPACT_Score, color = Tier)) +
        geom_jitter(height = jitter_h(), width = 0, size = 1, alpha = 0.9) +
        theme_minimal() +
        labs(x = if (identical(sel, "All")) "Chromosome" else "Position (Mb)",
             y = "IMPACT Score", title = "IMPACT plot") +
        theme(panel.grid = element_blank(), legend.position = "right") +
        scale_y_continuous(limits = c(y_min, y_max)) +
        scale_color_manual(values = tier_colors)

      # Format x-axis labels for single chromosome (Mb, no scientific notation)
      if (!identical(sel, "All")) {
        p <- p + scale_x_continuous(labels = function(x) paste0(round(x, 2), " Mb"))
      }

      ggplotly(p) %>% layout(yaxis = list(range = c(y_min, y_max)))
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

      yaxis3_list <- list(
        title = "IMPACT Score",
        autorange = dyn_y,
        tickmode = "auto",
        nticks = 10
      )

      pc %>% layout(xaxis = xaxis_list, yaxis3 = yaxis3_list)
    })

    # Use combined_plot in renderPlotly
    output$combinedPlot <- renderPlotly({
      p_combined()
    })

  })
}