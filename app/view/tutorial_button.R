# Tutorial button module for IMPACT-VIS

box::use(
  sf = shiny.fluent,
  shiny[moduleServer, NS, observeEvent],
)

box::use(
  app/logic/tutorial[build_tutorial],
)

#' Tutorial button UI
#' @param id Module namespace ID
#' @export
ui <- function(id) {
  ns <- NS(id)

  sf$CommandButton.shinyInput(
    inputId = ns("start_tutorial"),
    text = "Show Tutorial",
    iconProps = list(iconName = "LightBulb"),
    styles = list(
      root = list(
        marginRight = "10px",
        color = "#0078D4"
      )
    )
  )
}

#' Tutorial button server
#' @param id Module ID
#' @param parent_ns_prefix The namespace prefix for targeting elements in parent modules
#' @export
server <- function(id, parent_ns_prefix = "app-") {
  moduleServer(id, function(input, output, session) {
    # Build the tutorial guide with correct namespace prefix
    guide <- build_tutorial(ns_prefix = parent_ns_prefix)

    # Initialize cicerone (must be called in server)
    guide$init()

    # Start tutorial when button is clicked
    observeEvent(input$start_tutorial, {
      guide$start()
    })
  })
}
