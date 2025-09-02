# File: app/view/sidebar/filters_ui.R
box::use(
  shiny[NS, moduleServer, uiOutput],
  sf = shiny.fluent,
)

box::use(
  app/view/react[ToggleSection],
)


#' @description Filter controls UI
#' @export
ui <- function(id) {
  ns <- NS(id)

  ToggleSection(
    id = ns(id),
    label = "Variant Filtering",
    sf$Pivot(children = list(
      sf$PivotItem(
        headerText = "Quick Filters",
        children = sf$Stack(
          tokens = list(childrenGap = 10),
          children = list(
            sf$Label("ClinVar/ACMG Settings"),
            sf$Stack(
              horizontal = TRUE,
              tokens = list(childrenGap = 10),
              children = list(
                sf$PrimaryButton(ns("exclude_benign"), text = "Exclude Benign"),
                sf$PrimaryButton(ns("pathogenic_only"), text = "Pathogenic Only")
              )
            ),
            sf$Label("Genotype Settings"),
            sf$Stack(
              horizontal = TRUE,
              tokens = list(childrenGap = 10),
              children = list(
                sf$PrimaryButton(ns("heterozygous_only"), text = "Heterozygous Only"),
                sf$PrimaryButton(ns("homozygous_only"), text = "Homozygous Only")
              )
            ),
            sf$Label("Bravo Allele Frequency"),
            sf$Slider.shinyInput(
              label = "Bravo AF",
              min = 0.001,
              max = 1,
              step = 0.001,
              value = 0.05,
              inputId = ns("bravo_af_slider")
            )
          )
        )
      ),
      sf$PivotItem(
        headerText = "Advanced Filters",
        children = sf$Stack(
          tokens = list(childrenGap = 10),
          children = list(
            sf$Dropdown.shinyInput(
              label = "Select Filter Category",
              options = c(
                "Tier", "VarInfo", "Genes", "ClinVar", "Genotype",
                "Bravo AF", "ACMG Class", "Gene-Disease Association"
              ) |> lapply(function(c) list(key = c, text = c)),
              inputId = ns("filter_category")
            ),
            uiOutput(ns("filterUI")),
            sf$Stack(
              horizontal = TRUE,
              tokens = list(childrenGap = 10),
              children = list(
                sf$PrimaryButton(ns("submit_filter"), text = "Submit Filter"),
                sf$DefaultButton(ns("clear_filter"), text = "Clear Filters")
              )
            ),
            sf$Label("Active Filters"),
            uiOutput(ns("active_filters")),
            sf$Checkbox.shinyInput(ns("show_failed_qc"), label = "Show variants failing QC"),
            sf$Checkbox.shinyInput(ns("show_user_selected"), label = "Show user-selected variants")
          )
        )
      )
    ))
  )
}


#' Filter controls server stub
#' @export
server <- function(id) {
  moduleServer(id, function(input, output, session) {
    # Placeholder for dynamic filters logic
  })
}
