# File: app/view/sidebar/plot_settings.R
box::use(
  shiny[NS, moduleServer], 
  sf = shiny.fluent,
)

box::use(
  app/view/react[ToggleSection],
)

#' Plot  display settings UI
#' @export
ui <- function(id) {
  ns <- NS(id)
  
  ToggleSection(
    id = ns(id),
    label = "Plot Display",
    sf$Stack(
      tokens = list(childrenGap = 10), 
      sf$Dropdown(
          label = "Select Chromosome",
          options = c("All", as.character(1:22)) |> lapply(function(c) list(key = c, text = c)),
          selectedKey = "All",
          id = ns("chromosome")
      ),
      sf$Slider(
        label = "Top IMPACT Score SNV/Indels", min = 0, max = 2000, step = 100,
        value = 1000, id = ns("numVariants")
      ),
      sf$Checkbox(ns("overrideMax"), label = "Override maximum number plotted"),
      sf$Checkbox(ns("dynamic_y_axis"), label = "Dynamic Y-axis scaling", value = TRUE),
      sf$Slider(
        label = "Jitter Height", min = 0, max = 5, step = 0.5,
        value = 0.5, id = ns("jitter_height")
      )
    )
  )
}

#' Variant display server stub
#' @export
server <- function(id) {
  moduleServer(id, function(input, output, session) {
    # Placeholder for reactive variant display logic
  })
}