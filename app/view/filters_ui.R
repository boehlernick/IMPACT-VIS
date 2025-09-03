# File: app/view/sidebar/filters_ui.R
box::use(
  shiny[NS, moduleServer, observeEvent, reactiveVal, renderUI, uiOutput],
  sf = shiny.fluent,
)

box::use(
  SeqArray[seqSetFilter, seqGetData, seqResetFilter],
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
                    sf$PrimaryButton.shinyInput(ns("exclude_benign"), text = "Exclude Benign"),
                    sf$PrimaryButton.shinyInput(ns("pathogenic_only"), text = "Pathogenic Only")
              )
            ),
            sf$Label("Genotype Settings"),
            sf$Stack(
              horizontal = TRUE,
              tokens = list(childrenGap = 10),
              children = list(
                sf$PrimaryButton.shinyInput(ns("heterozygous_only"), text = "Heterozygous Only"),
                sf$PrimaryButton.shinyInput(ns("homozygous_only"), text = "Homozygous Only")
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
                sf$PrimaryButton(ns("submit_filter"), text = "Submit Filter"),
                sf$DefaultButton(ns("clear_filter"), text = "Clear Filters")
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
    observeEvent(input$exclude_benign, {
      filters <- active_filters()
      tmp <- filters$clinvar
      if (is.null(tmp)) tmp <- character(0)
      filters$clinvar <- c(tmp, "exclude_benign")
      active_filters(filters)
      clinvar_filter("exclude_benign")
      # If a GDS is currently open by the sample_input module, apply the filter immediately
      if (!is.null(sample_input_data) && !is.null(sample_input_data$gds_handle)) {
        gds_h <- sample_input_data$gds_handle()
        if (!is.null(gds_h)) {
          # get all variant ids and clinvar annotations
          vid_all <- tryCatch(seqGetData(gds_h, "variant.id"), error = function(e) integer(0))
          clinvar_all <- tryCatch(seqGetData(gds_h, "annotation/info/FunctionalAnnotation/clnsig"), error = function(e) rep("", length(vid_all)))
          clinvar_all[is.na(clinvar_all)] <- ""
          keep_idx <- which(!grepl("\\bbenign\\b", clinvar_all, ignore.case = TRUE))
          if (length(keep_idx) == 0) {
            seqSetFilter(gds_h, variant.id = integer(0), verbose = FALSE)
          } else {
            seqSetFilter(gds_h, variant.id = vid_all[keep_idx], verbose = FALSE)
          }
        }
      }
    })
    observeEvent(input$pathogenic_only, {
      filters <- active_filters()
      tmp <- filters$clinvar
      if (is.null(tmp)) tmp <- character(0)
      filters$clinvar <- c(tmp, "pathogenic_only")
      active_filters(filters)
      clinvar_filter("pathogenic_only")
      if (!is.null(sample_input_data) && !is.null(sample_input_data$gds_handle)) {
        gds_h <- sample_input_data$gds_handle()
        if (!is.null(gds_h)) {
          vid_all <- tryCatch(seqGetData(gds_h, "variant.id"), error = function(e) integer(0))
          clinvar_all <- tryCatch(seqGetData(gds_h, "annotation/info/FunctionalAnnotation/clnsig"), error = function(e) rep("", length(vid_all)))
          clinvar_all[is.na(clinvar_all)] <- ""
          pat_pattern <- "Pathogenic|Likely_pathogenic|Pathogenic/Likely_pathogenic"
          keep_idx <- which(grepl(pat_pattern, clinvar_all, ignore.case = TRUE))
          if (length(keep_idx) == 0) {
            seqSetFilter(gds_h, variant.id = integer(0), verbose = FALSE)
          } else {
            seqSetFilter(gds_h, variant.id = vid_all[keep_idx], verbose = FALSE)
          }
        }
      }
    })

    observeEvent(input$heterozygous_only, {
      filters <- active_filters()
      filters$genotype <- "het"
      active_filters(filters)
    })
    observeEvent(input$homozygous_only, {
      filters <- active_filters()
      filters$genotype <- "hom"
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
      if (!is.null(sample_input_data) && !is.null(sample_input_data$gds_handle)) {
        gds_h <- sample_input_data$gds_handle()
        if (!is.null(gds_h)) try(seqResetFilter(gds_h), silent = TRUE)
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
