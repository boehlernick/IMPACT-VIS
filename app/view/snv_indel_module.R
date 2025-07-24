# ─────────────────────────────────────────────────────────────────────────────
# Module: SNV/Indel File Selection with Dynamic Directory Support
# ─────────────────────────────────────────────────────────────────────────────

box::use(
  shiny[
    moduleServer, NS, tagList, selectInput, fileInput, verbatimTextOutput,
    textInput, renderText, reactive, observeEvent, updateSelectInput, req
  ]
)

box::use(
  app/logic/gds_loader[load_sample_id]
)

#' @export
ui <- function(id) {
  ns <- NS(id)
  
  tagList(
    # Text input to allow user to specify a custom directory
    textInput(ns("directory"), "GDS directory:", value = "data"),
    
    # Dropdown populated with .gds files from the selected directory
    selectInput(ns("gds_file"), "Select a GDS file:", choices = NULL),
    
    # Optional file upload (not used for populating dropdown)
    fileInput(ns("custom_file"), "Or upload a GDS file:"),
    
    # Status message output
    verbatimTextOutput(ns("status"))
  )
}


#' @export
server <- function(id) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns

    # Reactive expression to list .gds files in the selected directory
    gds_files <- reactive({
      dir_path <- input$directory
      if (dir.exists(dir_path)) {
        list.files(dir_path, pattern = "\\.gds$", full.names = FALSE)
      } else {
        character(0)
      }
    })

    # Update the dropdown whenever the directory input changes
    observeEvent(gds_files(), {
      updateSelectInput(session, "gds_file", choices = gds_files())
    })

    # Determine which file to load: uploaded or selected from dropdown
    selected_file <- reactive({
      if (!is.null(input$custom_file)) {
        input$custom_file$datapath
      } else if (!is.null(input$gds_file) && nzchar(input$gds_file)) {
        file.path(input$directory, input$gds_file)
      } else {
        NULL
      }
    })

    # Display status message after loading the selected GDS file
    output$status <- renderText({
      req(selected_file())
      sample_id <- load_sample_id(selected_file())
      paste("Sample", sample_id, "successfully loaded")
    })
  })
}
