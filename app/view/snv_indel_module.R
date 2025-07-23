box::use(
  shiny[moduleServer, NS, selectInput, fileInput, verbatimTextOutput, tagList, renderText, reactive, req]
)

box::use(
  app/logic/gds_loader[load_sample_id]
)

#' @export
ui <- function(id) {
  ns <- NS(id)
  
  tagList(
    selectInput(
      ns("default_file"),
      "Select a default GDS file:",
      choices = list.files("data", pattern = "\\.gds$", full.names = FALSE),
      selected = NULL
    ),
    fileInput(ns("custom_file"), "Or upload a GDS file:"),
    verbatimTextOutput(ns("status"))
  )
}

#' @export
server <- function(id) {
  moduleServer(id, function(input, output, session) {
    selected_file <- reactive({
      if (!is.null(input$custom_file)) {
        input$custom_file$datapath
      } else if (!is.null(input$default_file)) {
        file.path("data", input$default_file)
      } else {
        NULL
      }
    })
    
    output$status <- renderText({
      req(selected_file())
      sample_id <- load_sample_id(selected_file())
      paste("Sample", sample_id, "successfully loaded")
    })
  })
}
