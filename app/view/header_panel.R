# File: app/view/header_panel.R────────────────────────────────────────────
# Import required functions
box::use(
  sf = shiny.fluent,
  shiny[moduleServer],
)

#' @export
ui <- function(id) {
  # ns intentionally unused in this header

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
