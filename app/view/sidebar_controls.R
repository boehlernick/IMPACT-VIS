# File: app/view/sidebar_controls.R────────────────────────────────────────────
# ─────────────────────────────────────────────────────────────────────────────
# Import Submodules (stored in app/view/)
# ─────────────────────────────────────────────────────────────────────────────
box::use(
  shiny[NS, moduleServer, reactive, renderUI, uiOutput],
  sf = shiny.fluent,
  shinyFiles[shinyDirButton],
)

box::use(
  app/view/sidebar/export_ui,
  app/view/sidebar/filters_ui,
  app/view/sidebar/plot_settings,
  app/view/sidebar/sample_input,
  app/view/sidebar/tooltip_ui,
)

# ─────────────────────────────────────────────────────────────────────────────
# Main Sidebar Controls Module (Delegates to Submodules)
# ─────────────────────────────────────────────────────────────────────────────

#' @export
ui <- function(id) {
  ns <- NS(id)

  sf$Stack(
    tokens = list(childrenGap = 10),
    styles = list(
      root = list(
        padding = 5
      )
    ),
    style = list(width = 300),
    children = list(
      sample_input$ui(ns("sample_input")),
      plot_settings$ui(ns("plot_settings")),
      filters_ui$ui(ns("filters")),
      tooltip_ui$ui(ns("tooltip")),
      export_ui$ui(ns("export"))
    )
  )
}

#' @export
server <- function(id) {
  moduleServer(id, function(input, output, session) {
    sample_input$server("sample_input")
    plot_settings$server("plot_settings")
    filters_ui$server("filters")
    tooltip_ui$server("tooltip")
    export_ui$server("export")
  })
}
