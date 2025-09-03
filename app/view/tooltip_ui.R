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
    # Default selection keys (matching UI labels)
    defaults <- c("VarInfo", "Genes", "Chromosome", "Position", "IMPACT Score",
                  "ClinVar", "Genotype", "Bravo AF")

    selected <- reactive({
      # shiny.fluent ChoiceGroup returns selectedKeys as a character vector
      sel <- input$tooltip_vars
      if (is.null(sel) || length(sel) == 0) return(defaults)
      # ensure ordering: keep defaults first if present then any others in sel
      # but preserve user's chosen order as provided by the control
      sel
    })

    # Expose a small API so other modules can react to tooltip selection
    list(
      selected = selected,
      defaults = function() defaults
    )
  })
}