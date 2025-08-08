# File: app/view/header_panel.R────────────────────────────────────────────
# Import required functions
box::use(
  shiny[HTML, NS, div, img, moduleServer, tags, titlePanel],
  sf = shiny.fluent[Text, fluentPage],
)

#' @export
ui <- function(id) {
  ns <- NS(id)

  sf$Stack(
    horizontal = TRUE,
    verticalAlign = "center",
    style = list(
      height = "60px",
      padding = 5,
      backgroundColor = "#8DD3EE",
      borderBottom = "2px solid #e1dfdd"
    ),
    sf$Image(
      src = "static/IMPACT_transparent.png",
      style = "width: 100px"
    )
  )
}

# header panel server stub
#' @export
server <- function(id) {
  moduleServer(id, function(input, output, session) {
    # Placeholder for reactive variant display logic
  })
}
