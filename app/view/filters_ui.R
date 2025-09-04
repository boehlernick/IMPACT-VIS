# File: app/view/sidebar/filters_ui.R
box::use(
  shiny[NS, moduleServer, observeEvent, reactive, reactiveVal, renderUI, uiOutput],
  sf = shiny.fluent,
)

box::use(
  app/view/react[ToggleSection],
)
box::use(
  app/view/react[ToggleSection],
)

box::use(
  app/logic/data_manager,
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
            # ClinVar tag picker (chips). Rendered server-side so options come from open GDS.
            uiOutput(ns("clnsig_picker_ui")),
            sf$Label("Alt Allele Dosage"),
            sf$Stack(
              horizontal = TRUE,
              tokens = list(childrenGap = 10),
              children = list(
                sf$PrimaryButton.shinyInput(ns("alt_1"), text = "1"),
                sf$PrimaryButton.shinyInput(ns("alt_ge_2"), text = ">=2")
              )
            ),
            sf$Label("Bravo Allele Frequency"),
            sf$Slider.shinyInput(
              inputId = ns("bravo_af_slider"),
              label = "Bravo AF",
              min = 0.001,
              max = 1,
              step = 0.001,
              value = 0.05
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
              inputId = ns("filter_category"),
              label = "Select Filter Category",
              options = c(
                "Tier", "VarInfo", "Genes", "ClinVar", "Genotype",
                "Bravo AF", "ACMG Class", "Gene-Disease Association"
              ) |> lapply(function(c) list(key = c, text = c))
            ),
            uiOutput(ns("filterUI")),
            sf$Stack(
              horizontal = TRUE,
              tokens = list(childrenGap = 10),
              children = list(
                sf$PrimaryButton.shinyInput(ns("submit_filter"), text = "Submit Filter"),
                sf$DefaultButton.shinyInput(ns("clear_filter"), text = "Clear Filters")
              )
            ),
            sf$Label("Active Filters"),
            uiOutput(ns("active_filters")),
            sf$Checkbox.shinyInput(inputId = ns("show_failed_qc"), label = "Show variants failing QC"),
            sf$Checkbox.shinyInput(inputId = ns("show_user_selected"), label = "Show user-selected variants")
          )
        )
      )
    ))
  )
}


#' Filter controls server
#' @export
server <- function(id, sample_input_data = NULL) {
  moduleServer(id, function(input, output, session) {
    # Reactive: store active filters as a named list
    active_filters <- reactiveVal(list())
    clinvar_filter <- reactiveVal("none")

    # Quick filter button observers
    # Render available ClinVar terms from the open GDS and populate TagPicker
    term_options <- reactive({
      # sample_input_data exposes reactive getters for gds_handle() and gds_path()
      if (is.null(sample_input_data)) return(character(0))
      # Prefer using an open handle if available
      gds_h <- NULL
      try({ gds_h <- sample_input_data$gds_handle() }, silent = TRUE)
      if (!is.null(gds_h)) {
        return(tryCatch(data_manager$get_clnsig_terms(gds_h), error = function(e) character(0)))
      }
      # Fallback to using the gds_path (may be NULL)
      gds_path <- NULL
      try({ gds_path <- sample_input_data$gds_path() }, silent = TRUE)
      if (!is.null(gds_path) && nzchar(gds_path) && file.exists(gds_path)) {
        return(tryCatch(data_manager$get_clnsig_terms(gds_path), error = function(e) character(0)))
      }
      character(0)
    })

    output$clnsig_picker_ui <- renderUI({
      ns <- session$ns
      terms <- term_options()
      if (length(terms) == 0) {
        return(sf$Label("ClinVar: no terms available"))
      }
      # Dropdown options: shiny.fluent expects list(key=..., text=...)
      opts <- lapply(terms, function(t) list(key = t, text = t))
      # Use Dropdown with multiSelect = TRUE as a chips-like multi-select fallback
      sf$Dropdown.shinyInput(inputId = ns("clnsig_tags"), label = "ClinVar significance", options = opts, multiSelect = TRUE)
    })

    # When tags change, update active_filters and apply to open GDS immediately (user expectation)
    observeEvent(input$clnsig_tags, {
      sel <- input$clnsig_tags
      filters <- active_filters()
      if (is.null(filters)) filters <- list()
      # Replace clinvar selection with explicit selected terms
      filters$clinvar <- if (is.null(sel)) character(0) else as.character(sel)
      active_filters(filters)
      clinvar_filter(if (length(filters$clinvar) == 0) "none" else paste(filters$clinvar, collapse = ","))
      if (!is.null(sample_input_data) && !is.null(sample_input_data$gds_handle)) {
        # Prefer an open handle if present
        gds_h <- tryCatch(sample_input_data$gds_handle(), error = function(e) NULL)
        if (!is.null(gds_h)) {
          try(data_manager$apply_gds_filters(gds_h, filters = active_filters(), bravo_thresh = input$bravo_af_slider), silent = TRUE)
        } else {
          # Fallback: use gds_path helper that opens/closes the file
          gds_path <- tryCatch(sample_input_data$gds_path(), error = function(e) NULL)
          if (!is.null(gds_path) && nzchar(gds_path) && file.exists(gds_path)) {
            try(data_manager$apply_gds_filters_path(gds_path, filters = active_filters(), bravo_thresh = input$bravo_af_slider), silent = TRUE)
          }
        }
      }
    })

  # filters UI only updates the active_filters store and exposes APIs; actual
  # application of filters to loaded data is handled by `data_manager::load_gds_data`
  # which main_panel calls reactively.

    observeEvent(input$alt_1, {
      filters <- active_filters()
      filters$genotype <- "alt1"
      active_filters(filters)
    })
    observeEvent(input$alt_ge_2, {
      filters <- active_filters()
      filters$genotype <- "alt_ge2"
      active_filters(filters)
    })

    # Bravo AF slider: apply on change
    observeEvent(input$bravo_af_slider, {
      # store slider value in active filters listing (for UI)
      filters <- active_filters()
      filters$bravo <- input$bravo_af_slider
      active_filters(filters)
    })

    # Bravo AF slider reactive is directly available as input$bravo_af_slider

    # Advanced filter category placeholder: render specific UI based on selection
  output$filterUI <- renderUI({
      sel <- input$filter_category
      ns <- session$ns
      if (is.null(sel) || sel == "") return(NULL)
      switch(sel,
             "Bravo AF" = sf$Slider.shinyInput(inputId = ns("adv_bravo_af"), label = "Bravo AF (advanced)", min = 0, max = 1, step = 0.001, value = 0.05),
             "Tier" = htmltools::tags$div("Tier filter UI placeholder"),
             htmltools::tags$div("Filter UI not implemented yet")
      )
    })

    # Active filters UI
  output$active_filters <- renderUI({
      fl <- active_filters()
      if (length(fl) == 0) return(htmltools::tags$div("No active filters"))
      htmltools::tags$ul(lapply(names(fl), function(n) htmltools::tags$li(paste0(n, ': ', paste(fl[[n]], collapse = ', ')))))
    })
    # Clear filters / reset clinvar
    observeEvent(input$clear_filter, {
      active_filters(list())
      clinvar_filter("none")
      # Reset filters in GDS if open
      if (!is.null(sample_input_data) && !is.null(sample_input_data$gds_handle)) {
        gds_h <- sample_input_data$gds_handle()
        if (!is.null(gds_h)) data_manager$apply_gds_filters(gds_h, filters = list(), bravo_thresh = NULL)
      }
    })

    # Apply filters only when the user clicks 'Submit Filter'
    observeEvent(input$submit_filter, {
      if (!is.null(sample_input_data) && !is.null(sample_input_data$gds_handle)) {
        gds_h <- sample_input_data$gds_handle()
        if (!is.null(gds_h)) {
          data_manager$apply_gds_filters(gds_h, filters = active_filters(), bravo_thresh = input$bravo_af_slider)
        }
      }
    })

    # Expose API
    list(
      active_filters = function() active_filters(),
      bravo_af = function() input$bravo_af_slider,
      clinvar_filter = function() clinvar_filter(),
      clear_filters = function() {
        active_filters(list())
        clinvar_filter("none")
      }
    )
  })
}
