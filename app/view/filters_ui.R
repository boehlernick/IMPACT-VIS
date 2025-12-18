box::use(
  later[later],
  magrittr[`%>%`],
  sf = shiny.fluent,
  shiny[
    NS,
    debounce,
    moduleServer,
    observeEvent,
    reactive,
    reactiveVal,
    renderUI,
    uiOutput,
    tags,
  ],
  utils[read.delim],
)

box::use(
  app/logic/data_manager,
  app/logic/sample_loader[expected_sample_paths],
  app/view/react[ToggleSection],
)


#' @description Filter controls UI
#' @export
ui <- function(id) {
  ns <- NS(id)

  # Reusable styles for TooltipHost to display block and fill width
  tooltip_style <- list(root = list(display = "block", width = "100%"))
  # Reusable styles for buttons to fill their container width
  button_style <- list(root = list(width = "100%"))

  ToggleSection(
    id = ns(id),
    label = "Variant Filtering",
    sf$Pivot(children = list(
      # Quick Filters Tab
      sf$PivotItem(
        headerText = "Quick Filters",
        children = sf$Stack(
          tokens = list(childrenGap = 10),
          children = list(
            sf$PrimaryButton.shinyInput(ns("no_filters"), text = "Remove All Filters"),
            sf$TooltipHost(
              content = "Pathogenic/Likely pathogenic variants, ACMG 5/4, Bravo AF <= 1.0",
              delay = 0,
              styles = tooltip_style,
              sf$PrimaryButton.shinyInput(
                ns("impact_step_1"),
                text = "IMPACT Step 1",
                styles = button_style
              )
            ),
            sf$TooltipHost(
              content = "All ClinVar except benign/likely benign, ACMG 5/4/3, Bravo AF <= 0.10, Alt alleles >= 2",
              delay = 0,
              styles = tooltip_style,
              sf$PrimaryButton.shinyInput(
                ns("impact_step_2"),
                text = "IMPACT Step 2",
                styles = button_style
              )
            ),
            sf$TooltipHost(
              content = "All ClinVar except benign/likely benign, ACMG 5/4/3, Bravo AF <= 0.10, Alt alleles = 1",
              delay = 0,
              styles = tooltip_style,
              sf$PrimaryButton.shinyInput(
                ns("impact_step_3"),
                text = "IMPACT Step 3",
                styles = button_style
              )
            ),
            sf$TooltipHost(
              content = "Rare variants only: Bravo AF <= 0.01",
              delay = 0,
              styles = tooltip_style,
              sf$PrimaryButton.shinyInput(
                ns("impact_step_4"),
                text = "IMPACT Step 4",
                styles = button_style
              )
            ),
            sf$Stack(children = list(
              sf$Label("Bravo Allele Frequency"),
              sf$Slider.shinyInput(
                inputId = ns("bravo_af_slider"),
                label = "Bravo AF",
                min = 0.001,
                max = 1,
                step = 0.001,
                value = 0.05
              )
            ))
          )
        )
      ),

      # Advanced Filters Tab
      sf$PivotItem(
        headerText = "Advanced Filters",
        children = sf$Stack(
          tokens = list(childrenGap = 10),
          children = list(
            sf$Dropdown.shinyInput(
              inputId = ns("filter_category"),
              label = "Select Filter Category",
              options = c(
                "ClinVar",
                "Genotype",
                "Tier",
                "VarInfo",
                "Genes",
                "ACMG Class"
              ) %>% lapply(function(c) list(key = c, text = c))
            ),
            uiOutput(ns("dynamic_filter_ui")),
            sf$Stack(
              horizontal = TRUE,
              tokens = list(childrenGap = 10),
              children = list(
                sf$DefaultButton.shinyInput(ns("clear_filter"), text = "Clear Filters")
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


#' @description Filter controls server logic
#' @export
server <- function(id, sample_input_data = NULL) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns
    # Reactive store for active filters
    active_filters <- reactiveVal(list())
    clinvar_filter <- reactiveVal("none")
    # Flag to suppress slider observer during programmatic updates
    programmatic_bravo_update <- reactiveVal(FALSE)

    set_bravo_af <- function(value) {
      programmatic_bravo_update(TRUE)
      try(sf$updateSlider.shinyInput(session, "bravo_af_slider", value = value), silent = TRUE)
      # Reset flag after a short delay to allow UI update to complete
      later(function() programmatic_bravo_update(FALSE), delay = 0.1)
    }

    # SV genotype constants
    single_alt_gts <- c("0/1", "1/0", "0|1", "1|0")
    double_alt_gts <- c("1/1", "1|1")


    paths <- expected_sample_paths(NULL, "app/data")
    gda_path <- paths$gda

    gene_list <- NULL
    if (!is.null(gda_path) && file.exists(gda_path)) {
      df <- tryCatch(read.delim(gda_path, stringsAsFactors = FALSE), error = function(e) NULL)
      if (!is.null(df) && all(c("symbol", "globalScore") %in% names(df))) {
        df <- df[order(-df$globalScore), ]
        gene_list <- df
      }
    }


    # --- Quick Filters ---
    observeEvent(input$no_filters, {
      active_filters(list())
    })

    # Special handling for IMPACT Step 1: clear existing filters and apply
    # the defined ClinVar terms + ACMG classes in a single update so that
    # downstream reactives are triggered only once.
    observeEvent(input$impact_step_1, {
      cv_terms <- c(
        "Pathogenic",
        "Likely pathogenic",
        "Pathogenic, low penetrance",
        "Likely pathogenic, low penetrance",
        "Established risk allele",
        "Likely risk allele"
      )

      new_filters <- list(
        clinvar = cv_terms,
        acmg_class = c("5", "4"),
        bravo = 1,
        impact_step = "step_1"
      )
      # Single assignment updates the reactive store once.
      active_filters(new_filters)
      # Keep the clinvar_filter helper in sync for display/exports
      clinvar_filter(paste(cv_terms, collapse = ","))
      # Update slider UI without triggering observer
      set_bravo_af(1)
    })

    # IMPACT Step 2: clinvar = all except not provided/likely benign/benign,
    # acmg_class = 5,4,3, bravo = 0.10, genotype >=2
    observeEvent(input$impact_step_2, {
      cv_terms <- setdiff(
        term_options(),
        c("not provided", "Likely benign", "Benign")
      )
      new_filters <- list(
        clinvar = cv_terms,
        acmg_class = c("5", "4", "3"),
        bravo = 0.10,
        genotype = "alt_ge2",
        sv_genotype = double_alt_gts,
        impact_step = "step_2"
      )
      active_filters(new_filters)
      clinvar_filter(paste(cv_terms, collapse = ","))
      # Update slider visually (does not affect loading because consumers
      # prefer debounced filters' bravo value).
      set_bravo_af(0.10)
    })

    # IMPACT Step 3: same as step 2 but genotype == 1
    observeEvent(input$impact_step_3, {
      cv_terms <- setdiff(
        term_options(),
        c("not provided", "Likely benign", "Benign")
      )
      new_filters <- list(
        clinvar = cv_terms,
        acmg_class = c("5", "4", "3"),
        bravo = 0.10,
        genotype = "alt1",
        sv_genotype = single_alt_gts,
        impact_step = "step_3"
      )
      active_filters(new_filters)
      clinvar_filter(paste(cv_terms, collapse = ","))
      set_bravo_af(0.10)
    })

    # IMPACT Step 4: only Bravo AF = 0.01 (preserve other filters cleared)
    observeEvent(input$impact_step_4, {
      new_filters <- list(
        bravo = 0.01,
        impact_step = "step_4"
      )
      active_filters(new_filters)
      set_bravo_af(0.01)
    })

    # --- Advanced Filters: Dynamic UI ---
    output$dynamic_filter_ui <- renderUI({
      sel <- input$filter_category
      if (is.null(sel) || sel == "") {
        return(NULL)
      }

      switch(sel,
        "ClinVar" = sf$Stack(children = list(
          sf$Label("ClinVar/ACMG Settings"),
          uiOutput(ns("clnsig_picker_ui"))
        )),
        # Bravo AF moved to Quick Filters so omit here to avoid duplicate input
        "Genotype" = sf$Stack(children = list(
          sf$Label("Alt Allele Dosage"),
          sf$Stack(
            horizontal = TRUE,
            tokens = list(childrenGap = 10),
            children = list(
              sf$PrimaryButton.shinyInput(ns("alt_1"), text = "1"),
              sf$PrimaryButton.shinyInput(ns("alt_ge_2"), text = ">=2")
            )
          )
        )),
        "Tier" = sf$Stack(children = list(
          sf$Label("Tier Selection"),
          sf$Dropdown.shinyInput(
            inputId = ns("tier_picker"),
            label = "Select Tier(s)",
            options = lapply(c("1", "2", "3", "4"), function(t) list(key = t, text = t)),
            multiSelect = TRUE
          )
        )),
        "Genes" = sf$Stack(children = list(
          sf$TextField.shinyInput(
            inputId = ns("gene_query"),
            label = "Filter gene symbols",
            placeholder = "e.g. BRCA"
          ),
          uiOutput(ns("gene_picker_ui"))
        )),
        "ACMG Class" = sf$Stack(children = list(
          sf$Label("ACMG Class Selection"),
          sf$Dropdown.shinyInput(
            inputId = ns("acmg_class"),
            options = lapply(
              c("5", "4", "3", "2", "1", "NA"),
              function(x) list(key = x, text = x)
            ),
            multiSelect = TRUE,
            placeholder = "Any"
          )
        )),
        "VarInfo" = sf$Stack(children = list(
          sf$TextField.shinyInput(
            inputId = ns("varinfo_txt"),
            label = "VarInfo (Advanced)",
            placeholder = paste(
              "Paste IDs separated by comma/space/newlines.",
              "Examples: 6-32028988-T-G, 16-125003-AGAGGT-A,",
              "6_56893548_56896165_DEL_1, 10_133291288_133292503_DUP_1,",
              "1752061876.87515"
            ),
            multiline = TRUE, rows = 3
          ),
          uiOutput(ns("varinfo_status"))
        ))
      )
    })

    # --- ClinVar Picker ---
    term_options <- reactive({
      c(
        "Pathogenic", "Likely pathogenic", "Uncertain significance",
        "Likely benign", "Benign", "Pathogenic, low penetrance",
        "Likely pathogenic, low penetrance", "Established risk allele",
        "Likely risk allele", "Uncertain risk allele", "affects",
        "association", "drug response", "confers sensitivity",
        "protective", "other", "not provided"
      )
    })

    output$clnsig_picker_ui <- renderUI({
      terms <- term_options()
      if (length(terms) == 0) {
        return(sf$Label("ClinVar: no terms available"))
      }

      opts <- lapply(terms, function(t) list(key = t, text = t))
      sf$Dropdown.shinyInput(
        inputId = ns("clnsig_tags"),
        label = "ClinVar significance",
        options = opts,
        multiSelect = TRUE
      )
    })


    gene_query <- reactive(tolower(input$gene_query %||% "")) %>%
      debounce(250)


    gene_opts <- reactive({
      gl <- gene_list

      # If gene_list is NULL or not a data.frame, return no options safely
      if (is.null(gl) || !is.data.frame(gl) || nrow(gl) == 0) {
        return(list()) # empty options; dropdown renders but with no entries
      }

      q <- gene_query()
      if (nzchar(q)) {
        # guard symbol column existence before subsetting
        if (!"symbol" %in% names(gl)) {
          return(list())
        }
        gl <- gl[grepl(q, tolower(gl$symbol), fixed = TRUE), , drop = FALSE]
      }

      if (nrow(gl) == 0) {
        return(list())
      }

      lapply(seq_len(nrow(gl)), function(i) {
        # guard globalScore column existence
        score <- if ("globalScore" %in% names(gl)) gl$globalScore[i] else NA_real_
        list(
          key  = gl$symbol[i],
          text = sprintf("%s (%.2f)", gl$symbol[i], score)
        )
      })
    })

    output$gene_picker_ui <- renderUI({
      sf$Dropdown.shinyInput(
        inputId = ns("gene_picker"),
        label = "Select Genes",
        options = gene_opts(),
        multiSelect = TRUE
      )
    })

    observeEvent(gene_opts(),
      {
        sf$updateDropdown.shinyInput(session, ns("gene_picker"), options = gene_opts())
      },
      ignoreInit = TRUE
    )


    observeEvent(input$clnsig_tags,
      {
        sel <- input$clnsig_tags
        filters <- active_filters()
        new_val <- if (is.null(sel)) character(0) else as.character(sel)
        # Skip if value hasn't changed
        if (identical(filters$clinvar, new_val)) {
          return()
        }
        filters$clinvar <- new_val
        active_filters(filters)
        clinvar_filter(
          if (length(filters$clinvar) == 0) "none"
          else paste(filters$clinvar, collapse = ",")
        )
      },
      ignoreInit = TRUE
    )

    # --- Genotype Buttons ---
    observeEvent(input$alt_1,
      {
        filters <- active_filters()
        if (identical(filters$genotype, "alt1") &&
              identical(filters$sv_genotype, single_alt_gts)) {
          return()
        }
        filters$genotype <- "alt1"
        filters$sv_genotype <- single_alt_gts
        active_filters(filters)
      },
      ignoreInit = TRUE
    )

    observeEvent(input$alt_ge_2,
      {
        filters <- active_filters()
        if (identical(filters$genotype, "alt_ge2") &&
              identical(filters$sv_genotype, double_alt_gts)) {
          return()
        }
        filters$genotype <- "alt_ge2"
        filters$sv_genotype <- double_alt_gts
        active_filters(filters)
      },
      ignoreInit = TRUE
    )

    # --- Bravo AF Slider (debounced) ---
    # Create a debounced reactive for the slider so downstream consumers
    # don't react to every small change.
    bravo_debounced <- debounce(
      reactive(input$bravo_af_slider),
      300
    )

    observeEvent(bravo_debounced(),
      {
        filters <- active_filters()
        new_bravo <- bravo_debounced()

        # Skip if bravo value hasn't actually changed (avoids redundant
        # invalidation). Check both NULL case and value equality with tolerance
        # for floating point.
        if (!is.null(filters$bravo) && !is.null(new_bravo)) {
          if (isTRUE(all.equal(
            filters$bravo,
            new_bravo,
            tolerance = 0.001
          ))) {
            return()
          }
        }

        # Skip if this is a programmatic update from a quick filter button
        if (isTRUE(programmatic_bravo_update())) {
          return()
        }

        filters$bravo <- new_bravo
        active_filters(filters)
      },
      ignoreInit = TRUE
    )

    # --- Tier Picker ---
    observeEvent(input$tier_picker,
      {
        filters <- active_filters()
        new_val <- input$tier_picker
        if (identical(filters$tier, new_val)) {
          return()
        }
        filters$tier <- new_val
        active_filters(filters)
      },
      ignoreInit = TRUE
    )

    # --- Gene Picker ---
    observeEvent(input$gene_picker,
      {
        sel <- input$gene_picker
        filters <- active_filters()
        new_val <- if (is.null(sel)) character(0) else as.character(sel)
        if (identical(filters$genes, new_val)) {
          return()
        }
        filters$genes <- new_val
        active_filters(filters)
      },
      ignoreInit = TRUE
    )

    # --- ACMG Class Picker ---
    observeEvent(input$acmg_class,
      {
        sel <- input$acmg_class
        filters <- active_filters()
        new_val <- input$acmg_class
        if (identical(filters$acmg_class, new_val)) {
          return()
        }
        filters$acmg_class <- new_val
        active_filters(filters)
      },
      ignoreInit = TRUE
    )


    # ---- VarInfo (Advanced) ----

    # Debounced parsing of the free-form text field; avoids recomputes while
    # typing
    varinfo_tokens <- reactive({
      txt <- input$varinfo_txt
      if (is.null(txt) || !nzchar(txt)) {
        return(character())
      }
      # split on commas / semicolons / whitespace / newlines, trim, dedupe
      toks <- unique(trimws(unlist(
        strsplit(txt, "[,;\\r\\n\\t ]+")
      )))
      toks[nzchar(toks)]
    }) %>%
      debounce(400)

    # Update active_filters$varinfo whenever tokens change
    observeEvent(varinfo_tokens(),
      {
        filters <- active_filters()
        filters$varinfo <- varinfo_tokens()
        active_filters(filters)
      },
      ignoreInit = TRUE
    )

    # Small status preview to reassure users & keep UI snappy
    output$varinfo_status <- renderUI({
      toks <- varinfo_tokens()
      n <- length(toks)
      if (n == 0) {
        return(sf$Label("No VarInfo filter applied."))
      }
      preview <- paste(utils::head(toks, 3), collapse = ", ")
      if (n > 3) preview <- paste0(preview, ", +", n - 3, " more")
      sf$Label(paste0("VarInfo tokens: ", n, " (", preview, ")"))
    })


    # --- Active Filters Display ---
    output$active_filters <- renderUI({
      fl <- active_filters()
      if (length(fl) == 0) {
        return(htmltools::tags$div("No active filters"))
      }
      htmltools::tags$ul(
        lapply(names(fl), function(n) {
          htmltools::tags$li(paste0(n, ": ", paste(fl[[n]], collapse = ", ")))
        })
      )
    })

    # --- Clear Filters ---
    observeEvent(input$clear_filter, {
      active_filters(list())
      clinvar_filter("none")
    })

    # --- Submit Filters ---
    observeEvent(input$submit_filter, {
      if (!is.null(sample_input_data) && !is.null(sample_input_data$gds_handle)) {
        gds_h <- sample_input_data$gds_handle()
        if (!is.null(gds_h)) {
          data_manager$apply_gds_filters(
            gds_h,
            filters = active_filters(),
            bravo_thresh = input$bravo_af_slider
          )
        }
      }
    })

    # Provide a debounced reactive for consumers that want to avoid multiple
    # immediate rerenders when filters are changed programmatically. The
    # debounce delay is conservative (300 ms) and can be tuned.
    filters_reactive <- reactive({
      active_filters()
    })
    filters_reactive_debounced <- debounce(filters_reactive, 300)

    # --- Expose API ---
    list(
      active_filters = function() active_filters(),
      active_filters_debounced = function() filters_reactive_debounced(),
      bravo_af = function() input$bravo_af_slider,
      show_failed_qc = function() input$show_failed_qc %||% FALSE,
      clinvar_filter = function() clinvar_filter(),
      clear_filters = function() {
        active_filters(list())
        set_bravo_af(1)
        clinvar_filter("none")
      }
    )
  })
}
