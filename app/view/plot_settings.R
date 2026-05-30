# File: app/view/sidebar/plot_settings.R
box::use(
  SeqArray[seqClose, seqGetData, seqOpen],
  shiny[NS, moduleServer, observe, observeEvent, reactive, reactiveVal, showNotification],
  sf = shiny.fluent,
)

box::use(
  app/view/react[ToggleSection],
  app/logic/plot_gds[chromosome_choices],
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
        options = c("All", chromosome_choices()) |> lapply(function(c) list(key = c, text = c)),
        inputId = ns("chromosome"),
        value = "All"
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

#' Plot display settings server
#' @export
server <- function(id, sample_input_data = NULL) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns

    # Reactive wrappers for UI inputs
    # Ensure default is "All" so main_panel treats unset input as whole-genome
    chromosome <- reactive({
      sel <- input$chromosome
      if (is.null(sel) || length(sel) == 0) {
        return("All")
      }
      sel
    })
    # Keep the displayed Dropdown selection in sync (shiny.fluent updater)
    observe({
      # use module-scoped id (shiny.fluent expects control id within module)
      try(
        {
          sf$updateDropdown.shinyInput(inputId = "chromosome", selectedKey = input$chromosome)
        },
        silent = TRUE
      )
    })
    overrideMax <- reactive({
      isTRUE(input$overrideMax)
    })
    dynamic_y_axis <- reactive({
      isTRUE(input$dynamic_y_axis)
    })
    jitter_height <- reactive({
      input$jitter_height
    })

    # Initialize number of variants reactive with reasonable default
    numVariantsVal <- reactiveVal(1000)

    # Keep reactiveVal in sync with slider input
    observeEvent(input$numVariants,
      {
        numVariantsVal(as.integer(input$numVariants))
      },
      ignoreNULL = FALSE
    )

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
        # Prefer using the sample_input_data$gds_path() and open/read/close the GDS
        if (!is.null(sample_input_data)) {
          try(
            {
              gds_path <- sample_input_data$gds_path()
              if (!is.null(gds_path) && nzchar(gds_path) && file.exists(gds_path)) {
                gds <- seqOpen(gds_path)
                on.exit(seqClose(gds), add = TRUE)
                ids <- tryCatch(seqGetData(gds, "variant.id"), error = function(e) NULL)
                if (!is.null(ids)) total_variants <- length(ids)
              }
            },
            silent = TRUE
          )
        }

        if (!is.null(total_variants) && is.finite(total_variants)) {
          new_max <- as.integer(total_variants)
        }
      }

      # Update slider UI max using shiny.fluent helper
      tryCatch(
        {
          # use the shiny.fluent updater; inputId uses the control id (module-scoped)
          sf$updateSlider.shinyInput(
            inputId = "numVariants",
            max = new_max
          )
        },
        error = function(e) {
          showNotification("Unable to update numVariants slider max.", type = "warning")
        }
      )

      # Ensure stored value is within bounds and update UI value if clipped
      if (!is.null(numVariantsVal()) && length(numVariantsVal()) > 0 && numVariantsVal() > new_max) {
        numVariantsVal(new_max)
        try(
          {
            sf$updateSlider.shinyInput(inputId = "numVariants", value = numVariantsVal())
          },
          silent = TRUE
        )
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
