# ─────────────────────────────────────────────────────────────────────────────
# Imports
# ─────────────────────────────────────────────────────────────────────────────

box::use(
  shiny[...],
  sf = shiny.fluent,
  dplyr,
)

box::use(
  app/logic/sample_loader[get_sample_names],
)

# ─────────────────────────────────────────────────────────────────────────────
# UI
# ─────────────────────────────────────────────────────────────────────────────

#' Sample selection UI
#' @export
ui <- function(id) {
  ns <- NS(id)
  
  sample_names <- get_sample_names()
  
  
  options <- lapply(sample_names, function(name) {
    list(key = name, text = name)
  })
  
  
  sf$Stack(
    tokens = list(childrenGap = 10),
    children = list(
      sf$Dropdown.shinyInput(
        inputId = ns("sample_dropdown"),
        label = tags$div(
          tags$span("Current Sample"),
          sf$TooltipHost(
            content = "Change sample directory",
            sf$IconButton(
              id = ns("change_dir_btn"),
              iconProps = list(iconName = "FolderOpen"),
              styles = list(root = list(marginLeft = 10))
            )
          )
        ),
        options = options,
        placeholder = "Select a sample",
        multiSelect = FALSE,
        styles = list(root = list(width = "100%"))
    ))
  )
}

# ─────────────────────────────────────────────────────────────────────────────
# Server
# ─────────────────────────────────────────────────────────────────────────────

#' @export
server <- function(id) {
  moduleServer(id, function(input, output, session) {

    message("sample_input server module loaded")
    
    
  })
}
