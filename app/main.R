# ─────────────────────────────────────────────────────────────────────────────
# File: main.R
# ─────────────────────────────────────────────────────────────────────────────
# ─────────────────────────────────────────────────────────────────────────────
# Imports
# ─────────────────────────────────────────────────────────────────────────────
box::use(
  cicerone[use_cicerone],
  shiny[...],
  sf = shiny.fluent,
  shinyjs[useShinyjs],
)

box::use(
  app/styles/layout[
    border_style,
    main_container_style,
    main_panel_style,
    sidebar_style
  ],
  app/view/export_ui,
  app/view/filters_ui,
  app/view/header_panel,
  app/view/main_panel,
  app/view/plot_settings,
  app/view/sample_input,
  app/view/tooltip_ui,
)


# ─────────────────────────────────────────────────────────────────────────────
# UI Definition
# This function defines the top-level UI layout of the application.
# ─────────────────────────────────────────────────────────────────────────────


#' @export
ui <- function(id) {
  ns <- NS(id)
  sf$fluentPage(
    # Initialize cicerone JS/CSS for tutorial
    use_cicerone(),

    # Outer container UI margins
    tags$div(
      style = border_style,

      # Call header panel module
      header_panel$ui(ns("header_panel")),

      # Flexible vertical height container for sidebar and main panel UI
      tags$div(
        style = "display: flex; height: calc(100% - 60px);",

        # Side panel UI container definition
        tags$div(
          style = sidebar_style,
          # Sidebar control modules
          sf$Stack(
            tokens = list(childrenGap = 10),
            styles = list(
              root = list(
                padding = 5
              )
            ),
            style = list(width = 300),
            # Call the sidebar control modules
            children = list(
              sample_input$ui(ns("sample_input")),
              plot_settings$ui(ns("plot_settings")),
              filters_ui$ui(ns("filters")),
              tooltip_ui$ui(ns("tooltip")),
              export_ui$ui(ns("export"))
            )
          )
        ),
        # Main panel container definition
        tags$div(
          style = main_panel_style,
          main_panel$ui(ns("main_panel"))
        )
      )
    )
  )
}

# ─────────────────────────────────────────────────────────────────────────────
# Server Definition
# This function defines the top-level server logic of the application.
# ─────────────────────────────────────────────────────────────────────────────

#' @export
server <- function(id) {
  moduleServer(id, function(input, output, session) {
    # Calculate the namespace prefix for tutorial element targeting
    # The session$ns("") returns "app-" when id="app"
    ns_prefix <- paste0(session$ns(""))

    # Save output of sample_input module
    sample_input_data <- sample_input$server("sample_input")
    # Start plot settings server and capture its API (pass sample_input_data so slider max can reflect total variants)
    plot_settings_data <- plot_settings$server("plot_settings", sample_input_data)
    # Start filters server and capture its API so main panel can react to clinvar filters
    filters_data <- filters_ui$server("filters", sample_input_data)
    # Start tooltip server and capture selected tooltip variables
    tooltip_data <- tooltip_ui$server("tooltip")
    # Passing 'sample_input_data' and 'plot_settings_data' to the main_panel sibling module
    main_panel$server("main_panel", sample_input_data, plot_settings_data, filters_data, tooltip_data)
    # Pass sample_input_data to header_panel for variant count display
    # Pass ns_prefix for tutorial element targeting
    header_panel$server("header_panel", sample_input_data, parent_ns_prefix = ns_prefix)


    export_ui$server(
      "export",
      selected_sample_id = function() sample_input_data$sample_id() # <-- adjust to your accessor
    )
  })
}

options(shiny.maxRequestSize = 100 * 1024 ^ 2) # Increase file size limit to 100 MB
