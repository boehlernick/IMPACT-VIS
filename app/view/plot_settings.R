# File: app/view/sidebar/plot_settings.R
box::use(
  SeqArray[seqGetData],
  shiny[moduleServer, NS, observe, observeEvent, reactive, reactiveVal, showNotification, updateSliderInput],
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
      sf$Dropdown.shinyInput(
          label = "Select Chromosome",
          options = c("All", as.character(1:22)) |> lapply(function(c) list(key = c, text = c)),
          selectedKey = "All",
          inputId = ns("chromosome")
      ),
      sf$Slider.shinyInput(
        label = "Top IMPACT Score SNV/Indels", min = 0, max = 2000, step = 100,
        value = 1000, inputId = ns("numVariants")
      ),
      sf$Checkbox.shinyInput(ns("overrideMax"), label = "Override maximum number plotted"),
      sf$Checkbox.shinyInput(ns("dynamic_y_axis"), label = "Dynamic Y-axis scaling", value = TRUE),
      sf$Slider.shinyInput(
        label = "Jitter Height", min = 0, max = 5, step = 0.5,
        value = 0.5, inputId = ns("jitter_height")
      )
    )
  )
}

#' Variant display server stub
#' @export
server <- function(id, sample_input_data = NULL) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns

    # Reactive wrappers for UI inputs
    chromosome <- reactive({ input$chromosome })
    overrideMax <- reactive({ isTRUE(input$overrideMax) })
    dynamic_y_axis <- reactive({ isTRUE(input$dynamic_y_axis) })
    jitter_height <- reactive({ input$jitter_height })
    
    # Initialize number of variants reactive with reasonable default
    numVariantsVal <- reactiveVal(1000)

    # Keep reactiveVal in sync with slider input
    observeEvent(input$numVariants, {
      numVariantsVal(as.integer(input$numVariants))
    }, ignoreNULL = FALSE)

    # When overrideMax toggles or sample changes, update the slider max.
    # We expect the consumer to pass a `sample_input_data` object and call this module
    # in a context where `sample_input_data$gds_handle()` is available; otherwise we
    # fall back to the default max of 2000.
    observe({
      # default max
      max_default <- 2000L
      new_max <- max_default

      if (overrideMax()) {
        total_variants <- NULL
        if (!is.null(sample_input_data)) {
          # sample_input_data$gds_handle is a reactive returning the SeqArray handle or NULL
          try({
            handle <- sample_input_data$gds_handle()
            if (!is.null(handle)) total_variants <- length(seqGetData(handle, "variant.id"))
          }, silent = TRUE)
        }

        if (!is.null(total_variants) && is.finite(total_variants)) {
          new_max <- as.integer(total_variants)
        }
      }

      # Update slider UI max
      tryCatch({
        updateSliderInput(session, inputId = ns("numVariants"), max = new_max)
      }, error = function(e) {
        showNotification("Unable to update numVariants slider max.", type = "warning")
      })

      # Ensure stored value is within bounds
      if (!is.null(numVariantsVal()) && length(numVariantsVal()) > 0 && numVariantsVal() > new_max) {
        numVariantsVal(new_max)
      }
      
    })

    # Public API: return reactive getters so other modules can consume settings
    list(
      chromosome = chromosome,
      numVariants = reactive(numVariantsVal()),
      overrideMax = overrideMax,
      dynamic_y_axis = dynamic_y_axis,
      jitter_height = jitter_height
    )
  })
}