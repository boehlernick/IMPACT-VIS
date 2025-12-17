# File: app/view/sidebar/tooltip_ui.R
box::use(
  shiny[NS, moduleServer, observe, reactive, reactiveVal],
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
      # Note: inputId uses the label-based id (IMPACT_Calculation) so make_id() matches
      sf$Checkbox.shinyInput(inputId = ns("tooltip_IMPACT_Calculation"), label = "IMPACT Calculation", value = FALSE),
      sf$Checkbox.shinyInput(inputId = ns("tooltip_ClinVar"), label = "ClinVar", value = TRUE),
      # ClinVar disease annotations (default shown)
      sf$Checkbox.shinyInput(inputId = ns("tooltip_ClinVar_Disease"), label = "ClinVar Disease", value = TRUE),
      # Replace Genotype with per-allele dosage displays REF/ALT (both shown by default)
      sf$Checkbox.shinyInput(inputId = ns("tooltip_REF"), label = "REF", value = TRUE),
      sf$Checkbox.shinyInput(inputId = ns("tooltip_ALT"), label = "ALT", value = TRUE),
      sf$Checkbox.shinyInput(inputId = ns("tooltip_Bravo_AF"), label = "Bravo AF", value = TRUE),
      sf$Checkbox.shinyInput(inputId = ns("tooltip_ALoFT_Prediction"), label = "ALoFT Prediction", value = FALSE),
      sf$Checkbox.shinyInput(inputId = ns("tooltip_ALoFT_Score"), label = "ALoFT Score", value = FALSE)
    ))
  )
}

#' Tooltip variable selection server
#' @export
server <- function(id) {
  moduleServer(id, function(input, output, session) {
    # Define the list of friendly labels and corresponding input ids
    labels <- c(
      "VarInfo", "Genes", "Chromosome", "Position", "IMPACT Score",
      "IMPACT Calculation", "ClinVar", "ClinVar Disease", "REF", "ALT", "Bravo AF",
      "ALoFT Prediction", "ALoFT Score"
    )

    # Default checked set (used when inputs not yet rendered)
    defaults <- c(
      "VarInfo", "Genes", "Chromosome", "Position", "IMPACT Score",
      "ClinVar", "ClinVar Disease", "REF", "ALT", "Bravo AF"
    )

    # helper to convert label to input id used above
    make_id <- function(lbl) {
      # replace spaces and non-word characters with underscore
      paste0("tooltip_", gsub("[^A-Za-z0-9]", "_", lbl))
    }

    # persistent selection store so toggling the ToggleSection won't reset the choices
    stored <- reactiveVal(defaults)

    # selected reactive: prefer current inputs when present, otherwise fall back to stored/defaults
    selected <- reactive({
      # collect labels where the corresponding checkbox input is TRUE
      sel_vals <- vapply(labels, FUN.VALUE = "", FUN = function(lbl) {
        id <- make_id(lbl)
        val <- input[[id]]
        if (is.null(val)) {
          return("")
        }
        if (isTRUE(val)) {
          return(lbl)
        }
        ""
      })
      sel <- sel_vals[sel_vals != ""]
      # If none of the inputs are present yet, return stored defaults
      first_present <- !is.null(input[[make_id(labels[1])]])
      if (!first_present) {
        return(stored())
      }
      if (length(sel) == 0) character(0) else unname(sel)
    })

    # When user toggles, keep stored in sync so re-rendering won't reset
    observe({
      # only update stored when inputs are present
      if (is.null(input[[make_id(labels[1])]])) {
        return(NULL)
      }
      cur <- selected()
      stored(cur)
      NULL
    })

    # If inputs are (re)rendered we must push stored values back into the UI checkboxes
    observe({
      # wait until at least one input exists
      if (is.null(input[[make_id(labels[1])]])) {
        return(NULL)
      }
      cur_stored <- stored()
      # update each checkbox to match stored state
      try(
        {
          for (lbl in labels) {
            id <- make_id(lbl)
            checked <- lbl %in% cur_stored
            # shiny.fluent updater expects un-namespaced id inside module
            sf$updateCheckbox.shinyInput(inputId = id, checked = checked)
          }
        },
        silent = TRUE
      )
      NULL
    })

    # Expose API
    list(
      selected = selected,
      labels = function() labels
    )
  })
}
