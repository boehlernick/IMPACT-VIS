# ─────────────────────────────────────────────────────────────────────────────
# File: main.R
# Purpose: Top-level UI and server definitions for the Rhino application
# Structure: This file defines the exported `ui` and `server` functions that
# are loaded by `rhino::app()` from app.R. It serves as the entry point for
# the Shiny app and wires together the view modules.
# ─────────────────────────────────────────────────────────────────────────────
# ─────────────────────────────────────────────────────────────────────────────
# Imports
# ─────────────────────────────────────────────────────────────────────────────
# Import required functions for main.R
# Import the modules in app/view/
box::use(
  shiny[NS, div, img, moduleServer, tags, titlePanel, uiOutput],
  shiny.fluent[Text, fluentPage],
)

box::use(
  app / styles / layout[border_style, sidebar_style, main_panel_style],
  app / view / header_panel,
  app / view / main_panel,
  app / view / sidebar_controls,
)


# ─────────────────────────────────────────────────────────────────────────────
# UI Definition
# This function defines the top-level UI layout of the application.
# ─────────────────────────────────────────────────────────────────────────────


#' @export
ui <- function(id) {
  ns <- NS(id)
  fluentPage(

    # Outer container UI margins
    tags$div(style = border_style,

      # Call header panel module
      header_panel$ui(ns("header_panel")),

      # Flexible vertical height container for sidebar and main panel UI
      tags$div(style = "display: flex; height: calc(100% - 60px);",

        # Side panel UI container definition
        tags$div(style = sidebar_style,
          # Call sidebar control module
          sidebar_controls$ui(ns("sidebar_controls"))
        ),

        # Main panel container definition
        tags$div(style = main_panel_style,
          main_panel$ui(ns("main_panel"))
        ),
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
    message("main module loaded!")
    sidebar_controls$server("sidebar_controls")
  })
}
