# File: app/view/sidebar/export_ui.R
box::use(
  shiny[NS, moduleServer, observeEvent, reactiveVal, showNotification],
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
        inputId = ns("file_type"),
        label = "Select file type",
        options = c("png", "jpeg", "svg", "pdf") |> lapply(function(x) list(key = x, text = toupper(x))),
        selectedKey = "png"
      ),
      sf$Slider.shinyInput(
        inputId = ns("dpi"),
        label = "DPI (Resolution)",
        min = 72, max = 600, step = 50, value = 300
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
    # Expose selected export options and download triggers
    download_plot_req <- reactiveVal(NULL)
    download_data_req <- reactiveVal(NULL)

    observeEvent(input$download_plot, {
      download_plot_req(Sys.time())
      showNotification("Plot download requested", type = "message")
    })

    observeEvent(input$downloadData, {
      download_data_req(Sys.time())
      showNotification("Table download requested", type = "message")
    })

    list(
      file_type = function() input$file_type,
      dpi = function() input$dpi,
      download_plot = function() download_plot_req(),
      download_table = function() download_data_req()
    )
  })
}
