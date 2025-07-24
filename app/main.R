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
box::use(
  shiny[fluidPage, moduleServer, titlePanel]
)

# Import the modules in app/view/
box::use(
  app/view/sidebar_controls,
)


# ─────────────────────────────────────────────────────────────────────────────
# UI Definition
# This function defines the top-level UI layout of the application.
# It includes a title and the UI from the SNV/Indel module.
# ─────────────────────────────────────────────────────────────────────────────


#' @export
ui <- function(request) {
  fluidPage(
    titlePanel("IMPACT Visualization"),
    sidebar_controls$ui("snv_indel")  # Call the module's UI
  )
}

# ─────────────────────────────────────────────────────────────────────────────
# Server Definition
# This function defines the top-level server logic of the application.
# It delegates the reactive logic to the SNV/Indel module.
# ─────────────────────────────────────────────────────────────────────────────

#' @export
server <- function(id) {
  moduleServer(id, function(input, output, session) {
    print("Placeholder before Logic!")
  })
}
