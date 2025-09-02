# File: app/view/sidebar/export_ui.R
box::use(
  shiny[NS, moduleServer],
  sf = shiny.fluent,
)

box::use(
  app/view/react[ToggleSection],
)

#' Plot and data export UI
#' @export
ui <- function(id) {
  ns <- NS(id)

  ToggleSection(
    id = ns(id),
    label = "Export Options",
    initiallyVisible = FALSE,
    sf$Stack(tokens = list(childrenGap = 10), children = list(
      sf$Label("Export Options"),
      sf$Dropdown.shinyInput(
        label = "Select file type",
        options = c("png", "jpeg", "svg", "pdf") |> lapply(function(x) list(key = x, text = toupper(x))),
        selectedKey = "png",
        inputId = ns("file_type")
      ),
      sf$Slider.shinyInput(
        label = "DPI (Resolution)",
        min = 72, max = 600, step = 50, value = 300,
        inputId = ns("dpi")
      ),
      sf$Stack(horizontal = TRUE, tokens = list(childrenGap = 10), children = list(
        sf$PrimaryButton(ns("download_plot"), text = "Download Plot"),
        sf$DefaultButton(ns("downloadData"), text = "Download Table")
      ))
    ))
  )
}

#' Export controls server stub
#' @export
server <- function(id) {
  moduleServer(id, function(input, output, session) {
    # Placeholder for download logic
  })
}
