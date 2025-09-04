# ─────────────────────────────────────────────────────────────────────────────
# File: app/view/main_panel.R
# Main panel UI: shows combined plot and data preview table.
# ─────────────────────────────────────────────────────────────────────────────
box::use(
  ggplot2[ggplot],                 # (kept minimal; ggplot used implicitly by logic)
  plotly[plotlyOutput, renderPlotly],
  shiny[NS, moduleServer, reactive, req, renderTable, tableOutput,
        withProgress, incProgress],
  sf = shiny.fluent,
  utils[head]
)

box::use(
  app/logic/data_manager,
  app/logic/plot_gds,
  app/logic/plot_combine[combine_plots],
)

#' @export
ui <- function(id) {
  ns <- NS(id)
  sf$Stack(
    sf$Pivot(
      sf$PivotItem(
        headerText = "Plot",
        plotlyOutput(ns("combinedPlot"), height = "600px")
      ),
      sf$PivotItem(
        headerText = "Table",
        tableOutput(ns("data_preview"))
      )
    )
  )
}

#' @export
server <- function(
    id,
    sample_input_data,
    plot_settings_data = NULL,
    filters_data = NULL,
    tooltip_data = NULL
) {
  moduleServer(id, function(input, output, session) {

    # Load GDS data reactively (delegates to data_manager)
    gds_data <- reactive({
      gds_path <- sample_input_data$gds_path()
      if (is.null(gds_path) || !is.character(gds_path) || !nzchar(gds_path)) return(NULL)

      numVariants <- 1000L
      if (!is.null(plot_settings_data)) {
        nv <- plot_settings_data$numVariants()
        if (!is.null(nv) && !isTRUE(is.na(nv))) numVariants <- nv
      }

      withProgress(message = "Loading data...", value = 0, {
        incProgress(0.2)
        fl_list <- if (!is.null(filters_data) && !is.null(filters_data$active_filters)) {
          filters_data$active_filters()
        } else list()

        bravo_val <- if (!is.null(filters_data) && !is.null(filters_data$bravo_af)) {
          filters_data$bravo_af()
        } else NULL

        result <- data_manager$load_gds_data(
          gds_path,
          num_variants = numVariants,
          filters = fl_list,
          bravo_thresh = bravo_val
        )
        incProgress(1)
        result
      })
    })

    # Table preview
    output$data_preview <- renderTable({
      req(gds_data())
      head(gds_data())
    })

    # Reactive settings from external modules
    selected_chr <- reactive({
      if (is.null(plot_settings_data)) "All" else plot_settings_data$chromosome()
    })
    dynamic_y <- reactive({
      if (is.null(plot_settings_data)) FALSE else plot_settings_data$dynamic_y_axis()
    })
    jitter_h <- reactive({
      if (is.null(plot_settings_data)) 0.5 else plot_settings_data$jitter_height()
    })
    tooltip_fields <- reactive({
      if (!is.null(tooltip_data) && !is.null(tooltip_data$selected)) {
        tooltip_data$selected()
      } else {
        c("VarInfo", "Genes", "Chromosome", "Position",
          "IMPACT Score", "ClinVar", "REF", "ALT", "Bravo AF")
      }
    })

    # Baseline upper panels (static for now)
    cnv_plot <- plot_gds$baseline_cnv_plot() |> plotly::ggplotly()
    sv_plot  <- plot_gds$baseline_sv_plot()  |> plotly::ggplotly()

    # Build GDS plot (and capture y-range) via logic module
    gds_plot_bundle <- reactive({
      df <- gds_data()
      plot_gds$build_gds_plotly(
        df = df,
        selected_chr = selected_chr(),
        dynamic_y = dynamic_y(),
        jitter_height = jitter_h(),
        fields = tooltip_fields()
      )
    })

    # Combine 3 subplots and apply final layout via logic module
    p_combined <- reactive({
      combine_plots(
        sv_plot = sv_plot,
        cnv_plot = cnv_plot,
        gds = gds_plot_bundle(),
        selected_chr = selected_chr()
      )
    })

    output$combinedPlot <- renderPlotly({
      p_combined()
    })
  })
}