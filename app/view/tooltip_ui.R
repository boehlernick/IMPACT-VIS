# File: app/view/sidebar/tooltip_ui.R
box::use(
  shiny[NS, moduleServer, reactive], 
  sf = shiny.fluent,
)

box::use(
  app/view/react[ToggleSection],
)

#' Tooltip variable selection UI
#' @export
ui <- function(id) {
  ns <- NS(id)
  
  ToggleSection(
    id = ns(id),
    label = "Tooltip Variables",
    initiallyVisible = FALSE,
    sf$Stack(tokens = list(childrenGap = 10), children = list(
      sf$Label("Tooltip Variables"),
      # Individual checkboxes so user can toggle each field on/off
      # Default checked ones will be set in the 'value' argument
      sf$Checkbox.shinyInput(inputId = ns("tooltip_VarInfo"), label = "VarInfo", value = TRUE),
      sf$Checkbox.shinyInput(inputId = ns("tooltip_Genes"), label = "Genes", value = TRUE),
      sf$Checkbox.shinyInput(inputId = ns("tooltip_Chromosome"), label = "Chromosome", value = TRUE),
      sf$Checkbox.shinyInput(inputId = ns("tooltip_Position"), label = "Position", value = TRUE),
      sf$Checkbox.shinyInput(inputId = ns("tooltip_IMPACT_Score"), label = "IMPACT Score", value = TRUE),
      sf$Checkbox.shinyInput(inputId = ns("tooltip_IMPACT_Calculation"), label = "IMPACT Calculation", value = FALSE),
      sf$Checkbox.shinyInput(inputId = ns("tooltip_ClinVar"), label = "ClinVar", value = TRUE),
      sf$Checkbox.shinyInput(inputId = ns("tooltip_Genotype"), label = "Genotype", value = TRUE),
      sf$Checkbox.shinyInput(inputId = ns("tooltip_Bravo_AF"), label = "Bravo AF", value = TRUE),
      sf$Checkbox.shinyInput(inputId = ns("tooltip_ALoFT_Prediction"), label = "ALoFT Prediction", value = FALSE),
      sf$Checkbox.shinyInput(inputId = ns("tooltip_ALoFT_Score"), label = "ALoFT Score", value = FALSE)
    ))
  )
}

#' Tooltip variable server stub
#' @export
server <- function(id) {
  moduleServer(id, function(input, output, session) {
    # Define the list of friendly labels and corresponding input ids
    labels <- c("VarInfo", "Genes", "Chromosome", "Position", "IMPACT Score",
                "IMPACT Calculation", "ClinVar", "Genotype", "Bravo AF",
                "ALoFT Prediction", "ALoFT Score")

    # helper to convert label to input id used above
    make_id <- function(lbl) {
      # replace spaces and non-word characters with underscore
      paste0("tooltip_", gsub("[^A-Za-z0-9]", "_", lbl))
    }

    selected <- reactive({
      # collect labels where the corresponding checkbox input is TRUE
      sel <- vapply(labels, FUN.VALUE = "", FUN = function(lbl) {
        id <- make_id(lbl)
        val <- input[[id]]
        if (is.null(val)) return("")
        if (isTRUE(val)) return(lbl)
        ""
      })
      sel <- sel[sel != ""]
      # If none selected, return empty character vector (no tooltips)
      if (length(sel) == 0) character(0) else unname(sel)
    })

    # Expose API
    list(
      selected = selected,
      labels = function() labels
    )
  })
}