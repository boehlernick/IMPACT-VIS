# File: app/view/sidebar/tooltip_ui.R
box::use(
  shiny[NS, moduleServer], 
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
      sf$ChoiceGroup.shinyInput(
        inputId = ns("tooltip_vars"),
        label = "Select variables:",
        options = c("VarInfo", "Genes", "Chromosome", "Position", "IMPACT Score", "IMPACT Calculation",
                    "ClinVar", "Genotype", "Bravo AF", "ALoFT Prediction", "ALoFT Score") |> lapply(function(x) list(key = x, text = x)),
        selectedKeys = c("VarInfo", "Genes", "Chromosome", "Position", "IMPACT Score", "IMPACT Calculation",
                         "ClinVar", "Genotype", "Bravo AF", "ALoFT Prediction", "ALoFT Score")
      )
    ))
  )
}

#' Tooltip variable server stub
#' @export
server <- function(id) {
  moduleServer(id, function(input, output, session) {
    # Placeholder for tooltip customization
  })
}