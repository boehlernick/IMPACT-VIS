# File: app/view/main_panel.R──────────────────────────────────────────────────
box::use(
  shiny[NS, moduleServer, reactive, renderUI, tabPanel, tabsetPanel, uiOutput],
  sf = shiny.fluent,
  shinyFiles[shinyDirButton],
)



# Main Panel UI
#' @export
ui <- function(id) {
  ns <- NS(id)
  sf$Stack(
    print("placeholder")
  )
}