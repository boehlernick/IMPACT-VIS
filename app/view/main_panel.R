box::use(
  DT,
  plotly[config, event_data, plotlyOutput, renderPlotly],
  shiny,
  sf = shiny.fluent,
  utils[head],
)

box::use(
  app/logic/data_manager,
  app/logic/error_handler[format_error_summary, show_error, show_success, show_warning],
  app/logic/plot_cnv,
  app/logic/plot_combine[combine_plots],
  app/logic/plot_gds,
  app/logic/plot_sv,
  app/view/cnv_variant_modal,
  app/view/sv_variant_modal,
  app/view/variant_modal,
)

#' @description Main panel UI for plot and table display
#' @export
ui <- function(id) {
  ns <- shiny$NS(id)
  sf$Stack(
    shiny$div(id = ns("main_pivot"),
      sf$Pivot(
        sf$PivotItem(
          headerText = "Plot",
          shiny$tagList(
            plotlyOutput(ns("combinedPlot"), height = "600px"),
            # variant modal UI reactOutput is rendered here
            variant_modal$ui(ns("variant_modal")),
            # CNV-specific modal
            cnv_variant_modal$ui(ns("cnv_variant_modal")),
            # SV-specific modal
            sv_variant_modal$ui(ns("sv_variant_modal"))
          )
        ),
        sf$PivotItem(
          headerText = "SNV/Indel Table",
          shiny$tagList(
            shiny$div(style = "overflow-x: auto; max-height: 600px; overflow-y: auto;",
              DT$DTOutput(ns("snv_table"))
            )
          )
        ),
        sf$PivotItem(
          headerText = "SV Table",
          shiny$tagList(
            shiny$div(style = "overflow-x: auto; max-height: 600px; overflow-y: auto;",
              DT$DTOutput(ns("sv_table"))
            )
          )
        ),
        sf$PivotItem(
          headerText = "CNV Table",
          shiny$tagList(
            shiny$div(style = "overflow-x: auto; max-height: 600px; overflow-y: auto;",
              DT$DTOutput(ns("cnv_table"))
            )
          )
        )
      )
    ),
    # client-side handler registered after the Pivot so tabs are present
    shiny$tags$script(shiny$HTML(sprintf(
      "(function() {\n  function adjustVisibleDataTables() {\n    if (!window.jQuery || !jQuery.fn || !jQuery.fn.dataTable) return;\n    try {\n      jQuery.fn.dataTable.tables({ visible: true, api: true }).columns.adjust();\n    } catch (e) {}\n  }\n\n  Shiny.addCustomMessageHandler('switch_to_plot', function(msg) {\n    var root = document.getElementById('%s');\n    if (!root) return;\n    var tabs = root.querySelectorAll('[role=\\\"tab\\\"]');\n    if (tabs && tabs.length > 0) tabs[0].click();\n    setTimeout(adjustVisibleDataTables, 0);\n    setTimeout(adjustVisibleDataTables, 100);\n  });\n\n  document.addEventListener('click', function(evt) {\n    var el = evt.target;\n    if (!el || !el.closest) return;\n    var tab = el.closest('[role=\\\"tab\\\"]');\n    if (!tab) return;\n    setTimeout(adjustVisibleDataTables, 0);\n    setTimeout(adjustVisibleDataTables, 100);\n  });\n\n  window.addEventListener('resize', function() {\n    setTimeout(adjustVisibleDataTables, 0);\n  });\n})();",
      ns("main_pivot")
    ))),
    shiny$tags$style(shiny$HTML("\n      .dataTables_wrapper table.dataTable thead th {\n        white-space: nowrap;\n      }\n      .dataTables_wrapper table.dataTable tbody td {\n        white-space: nowrap;\n        overflow: hidden;\n        text-overflow: ellipsis;\n        max-width: 340px;\n      }\n      .dt-truncate-varinfo {\n        display: inline-block;\n        max-width: 180px;\n        overflow: hidden;\n        text-overflow: ellipsis;\n        white-space: nowrap;\n        vertical-align: top;\n      }\n      table.dataTable.compact tbody td,\n      table.dataTable.compact thead th {\n        padding: 4px 8px;\n        vertical-align: top;\n      }\n      table.dataTable.compact tbody td {\n        line-height: 1.2;\n      }\n      table.dataTable tbody tr.snv-curated-row > td {\n        background-color: #eef7ff !important;\n      }\n      table.dataTable tbody tr.snv-curated-row > td:first-child {\n        box-shadow: inset 3px 0 0 #3a7bd5;\n      }\n      table.dataTable tbody tr.sv-deletion > td {\n        background-color: #ffebeb !important;\n      }\n      table.dataTable tbody tr.sv-deletion > td:first-child {\n        box-shadow: inset 3px 0 0 #d84b4b;\n      }\n      table.dataTable tbody tr.sv-duplication > td {\n        background-color: #eaf2ff !important;\n      }\n      table.dataTable tbody tr.sv-duplication > td:first-child {\n        box-shadow: inset 3px 0 0 #3a7bd5;\n      }\n      table.dataTable tbody tr.sv-insertion > td {\n        background-color: #f4edff !important;\n      }\n      table.dataTable tbody tr.sv-insertion > td:first-child {\n        box-shadow: inset 3px 0 0 #8b63d6;\n      }\n      table.dataTable tbody tr.sv-inversion > td {\n        background-color: #fff4e6 !important;\n      }\n      table.dataTable tbody tr.sv-inversion > td:first-child {\n        box-shadow: inset 3px 0 0 #e08a2e;\n      }\n      table.dataTable tbody tr.sv-translocation > td {\n        background-color: #fff8df !important;\n      }\n      table.dataTable tbody tr.sv-translocation > td:first-child {\n        box-shadow: inset 3px 0 0 #d6a500;\n      }\n      table.dataTable tbody tr.sv-other > td {\n        background-color: #f3f3f3 !important;\n      }\n      table.dataTable tbody tr.sv-other > td:first-child {\n        box-shadow: inset 3px 0 0 #9b9b9b;\n      }\n      table.dataTable tbody tr.cnv-curated-dup > td {\n        background-color: #eaf2ff !important;\n      }\n      table.dataTable tbody tr.cnv-curated-dup > td:first-child {\n        box-shadow: inset 3px 0 0 #3a7bd5;\n      }\n      table.dataTable tbody tr.cnv-curated-del > td {\n        background-color: #ffebeb !important;\n      }\n      table.dataTable tbody tr.cnv-curated-del > td:first-child {\n        box-shadow: inset 3px 0 0 #d84b4b;\n      }\n      table.dataTable tbody tr.cnv-dup > td {\n        background-color: #f4f8ff !important;\n      }\n      table.dataTable tbody tr.cnv-dup > td:first-child {\n        box-shadow: inset 3px 0 0 #8fb0e8;\n      }\n      table.dataTable tbody tr.cnv-del > td {\n        background-color: #fff3f3 !important;\n      }\n      table.dataTable tbody tr.cnv-del > td:first-child {\n        box-shadow: inset 3px 0 0 #e6a0a0;\n      }\n    "))
  )
}

#' @description Main panel server logic for data loading and visualization
#' @export
server <- function(
  id,
  sample_input_data,
  plot_settings_data = NULL,
  filters_data = NULL,
  tooltip_data = NULL
) {
  shiny$moduleServer(id, function(input, output, session) {
    # Load GDS data reactively (delegates to data_manager)
    gds_data <- shiny$reactive({
      gds_path <- sample_input_data$gds_path()
      if (is.null(gds_path) || !is.character(gds_path) || !nzchar(gds_path)) {
        return(NULL)
      }

      numVariants <- 1000L
      if (!is.null(plot_settings_data)) {
        nv <- plot_settings_data$numVariants()
        if (!is.null(nv) && !isTRUE(is.na(nv))) numVariants <- nv
      }

      shiny$withProgress(message = "Loading data...", value = 0, {
        shiny$incProgress(0.2)
        fl_list <- if (!is.null(filters_data) &&
          !is.null(
            filters_data$active_filters_debounced
          )) {
          filters_data$active_filters_debounced()
        } else {
          list()
        }

        # Extract bravo from the debounced filter list instead of reading
        # raw slider. This ensures gds_data only invalidates once per
        # filter change
        bravo_val <- if (!is.null(fl_list) && !is.null(fl_list$bravo)) {
          fl_list$bravo
        } else {
          NULL
        }

        result <- tryCatch(
          {
            data_manager$load_gds_data(
              gds_path,
              num_variants = numVariants,
              filters = fl_list,
              bravo_thresh = bravo_val
            )
          },
          error = function(e) {
            show_error(
              session,
              "SNV Data Load Failed",
              "Unable to load SNV (GDS) data.",
              paste("Error:", e$message)
            )
            NULL
          },
          warning = function(w) {
            show_warning(
              session,
              "SNV Data Load Warning",
              paste("Warning:", w$message)
            )
            NULL
          }
        )
        shiny$incProgress(1)
        result
      })
    })

    # Reactive settings from external modules
    selected_chr <- shiny$reactive({
      if (is.null(plot_settings_data)) "All" else plot_settings_data$chromosome()
    })
    dynamic_y <- shiny$reactive({
      if (is.null(plot_settings_data)) FALSE else plot_settings_data$dynamic_y_axis()
    })
    jitter_h <- shiny$reactive({
      if (is.null(plot_settings_data)) 0.5 else plot_settings_data$jitter_height()
    })
    tooltip_fields <- shiny$reactive({
      if (!is.null(tooltip_data) && !is.null(tooltip_data$selected)) {
        tooltip_data$selected()
      } else {
        c(
          "VarInfo", "Genes", "Chromosome", "Position",
          "IMPACT Score", "ClinVar", "REF", "ALT", "Bravo AF"
        )
      }
    })

    # Ensure VariantKey generation matches plot_gds (Chrom_Pos_REFdosage_ALTdosage)
    build_variant_key <- function(df) {
      ref <- if ("REF_dosage" %in% names(df)) df$REF_dosage else if ("REF" %in% names(df)) df$REF else ""
      alt <- if ("ALT_dosage" %in% names(df)) df$ALT_dosage else if ("ALT" %in% names(df)) df$ALT else ""
      ref[is.na(ref)] <- ""
      alt[is.na(alt)] <- ""
      paste0(df$Chromosome, "_", df$Position, "_", ref, "_", alt)
    }

    # Baseline upper panels (static for now)

    # SV plot reactive: produce SV subplot from sample's SV file when available


    # Notify user if CNV file missing or malformed. Only notify once per sample selection.
    last_sample_notified <- shiny$reactiveVal(NULL)
    shiny$observeEvent(
      {
        sample_input_data$sample_file_paths()
        sample_input_data$cnv_status()
      },
      {
        paths <- sample_input_data$sample_file_paths()
        samp <- NULL
        if (!is.null(paths) && !is.null(paths$snv)) samp <- basename(paths$snv)
        status <- tryCatch(sample_input_data$cnv_status(), error = function(e) NULL)
        if (is.null(samp) || identical(samp, last_sample_notified())) {
          return()
        }
        if (!is.null(status) && nzchar(status) &&
            !identical(status, "present")) {
          if (identical(status, "missing")) {
            try(
              shiny$showNotification(
                "No CNV file found for the selected sample; ",
                "showing baseline CNV plot.",
                type = "warning",
                duration = 10
              ),
              silent = TRUE
            )
          } else if (identical(status, "malformed")) {
            try(
              shiny$showNotification(
                "CNV file present but could not be parsed; ",
                "showing baseline CNV plot.",
                type = "warning",
                duration = 10
              ),
              silent = TRUE
            )
          } else {
            try(
              shiny$showNotification(
                "CNV status: unknown",
                type = "warning",
                duration = 10
              ),
              silent = TRUE
            )
          }
        }
        last_sample_notified(samp)
      },
      ignoreNULL = FALSE
    )

    # Build GDS plot (and capture y-range) via logic module
    # initialize variant modal server; determine a stable sample id
    # (prefer explicit sample_id if provided)
    sample_id <- shiny$reactive({
      sid <- NULL
      if (!is.null(sample_input_data) && !is.null(sample_input_data$sample_id)) {
        sid <- tryCatch(sample_input_data$sample_id(), error = function(e) NULL)
      }
      if (is.null(sid) || !nzchar(sid)) {
        # fallback to gds_path basename
        gp <- tryCatch(sample_input_data$gds_path(), error = function(e) NULL)
        if (!is.null(gp) && nzchar(gp)) sid <- basename(gp)
      }
      sid
    })

    # compute data_dir from gds_path directory (fallback to app/data)
    data_dir_reactive <- shiny$reactive({
      gp <- tryCatch(sample_input_data$gds_path(), error = function(e) NULL)
      if (is.null(gp) || !nzchar(gp)) {
        return(file.path(getwd(), "app", "data"))
      }
      d <- dirname(gp)
      if (nzchar(d)) d else file.path(getwd(), "app", "data")
    })

    modal_api <- variant_modal$server(
      "variant_modal",
      sample_id = sample_id,
      get_variant_info = shiny$reactive({
        # ensure VariantKey exists in gds_data
        df <- gds_data()
        if (is.null(df) || nrow(df) == 0) {
          return(data.frame())
        }
        if (!"VariantKey" %in% names(df)) {
          df$VariantKey <- build_variant_key(df)
        }
        df
      }),
      data_dir = data_dir_reactive
    )

    # CNV modal server: provide sample_id and getter for CNV table (used to map click keys)
    cnv_modal_api <- cnv_variant_modal$server(
      "cnv_variant_modal",
      sample_id = sample_id,
      get_cnv_info = shiny$reactive({
        # attempt to obtain cnv file path and load it
        paths <- tryCatch(sample_input_data$sample_file_paths(), error = function(e) NULL)
        cnv_fp <- NULL
        if (!is.null(paths) && !is.null(paths$cnv)) cnv_fp <- paths$cnv
        if (is.null(cnv_fp) || !nzchar(cnv_fp) || !file.exists(cnv_fp)) {
          return(data.frame())
        }
        df <- tryCatch(plot_cnv$load_cnv_data(cnv_fp), error = function(e) data.frame())
        if (is.null(df)) df <- data.frame()
        df
      }),
      data_dir = data_dir_reactive
    )

    # CNV plot reactive: produce CNV subplot from sample's CNV file when available
    cnv_plot <- shiny$reactive({
      cnv_fp <- NULL
      if (!is.null(sample_input_data) && !is.null(sample_input_data$sample_file_paths)) {
        paths <- tryCatch(sample_input_data$sample_file_paths(), error = function(e) NULL)
        if (!is.null(paths) && !is.null(paths$cnv)) cnv_fp <- paths$cnv
      }

      sel_chr <- tryCatch(
        {
          if (!is.null(plot_settings_data)) plot_settings_data$chromosome() else "All"
        },
        error = function(e) "All"
      )

      tryCatch(
        {
          if (!is.null(cnv_fp) && nzchar(cnv_fp)) {
            show_qc <- if (!is.null(filters_data) &&
              !is.null(
                filters_data$show_failed_qc
              )) {
              tryCatch(
                filters_data$show_failed_qc(),
                error = function(e) FALSE
              )
            } else {
              FALSE
            }
            plot_cnv$cnv_plotly(
              cnv_fp,
              sel_chr,
              variant_states = cnv_modal_api$states(),
              show_failed_qc = show_qc
            )
          } else {
            plot_cnv$baseline_cnv_plotly()
          }
        },
        error = function(e) plot_cnv$baseline_cnv_plotly()
      )
    })

    # SV modal server: provide sample_id and getter for SV table
    sv_modal_api <- sv_variant_modal$server(
      "sv_variant_modal",
      sample_id = sample_id,
      get_sv_info = shiny$reactive({
        paths <- tryCatch(sample_input_data$sample_file_paths(), error = function(e) NULL)
        sv_fp <- NULL
        if (!is.null(paths) && !is.null(paths$sv)) sv_fp <- paths$sv
        if (is.null(sv_fp) || !nzchar(sv_fp) || !file.exists(sv_fp)) {
          return(data.frame())
        }
        df <- tryCatch(plot_sv$load_sv_data(sv_fp), error = function(e) data.frame())
        if (is.null(df)) df <- data.frame()
        df
      }),
      data_dir = data_dir_reactive
    )

    # SV plot reactive: produce SV subplot from sample's SV file when available
    sv_plot <- shiny$reactive({
      sv_fp <- NULL
      if (!is.null(sample_input_data) && !is.null(sample_input_data$sample_file_paths)) {
        paths <- tryCatch(sample_input_data$sample_file_paths(), error = function(e) NULL)
        if (!is.null(paths) && !is.null(paths$sv)) sv_fp <- paths$sv
      }

      sel_chr <- tryCatch(
        {
          if (!is.null(plot_settings_data)) plot_settings_data$chromosome() else "All"
        },
        error = function(e) "All"
      )

      tryCatch(
        {
          if (!is.null(sv_fp) && nzchar(sv_fp)) {
            sv_df <- tryCatch(
              plot_sv$load_sv_data(sv_fp),
              error = function(e) NULL
            )
            if (!is.null(sv_df) && nrow(sv_df) > 0) {
              show_qc <- if (!is.null(filters_data) &&
                !is.null(
                  filters_data$show_failed_qc
                )) {
                tryCatch(
                  filters_data$show_failed_qc(),
                  error = function(e) FALSE
                )
              } else {
                FALSE
              }
              # Obtain ACMG class selection from filters (create reactive
              # dependency)
              acmg_sel <- NULL
              sv_gt <- NULL
              if (!is.null(filters_data) &&
                !is.null(
                  filters_data$active_filters_debounced
                )) {
                fl <- tryCatch(
                  filters_data$active_filters_debounced(),
                  error = function(e) list()
                )
                if (!is.null(fl) && length(fl) > 0) {
                  if (!is.null(fl) && length(fl) > 0 &&
                    !is.null(fl$acmg_class)) {
                    acmg_sel <- fl$acmg_class
                  }
                  if (!is.null(fl$sv_genotype)) sv_gt <- fl$sv_genotype
                }
              }

              plot_sv$sv_plotly(
                sv_fp, sel_chr,
                variant_states = sv_modal_api$states(),
                show_failed_qc = show_qc,
                acmg_filter = acmg_sel,
                sv_genotype = sv_gt
              )
            } else {
              plot_sv$baseline_sv_plotly()
            }
          } else {
            plot_sv$baseline_sv_plotly()
          }
        },
        error = function(e) plot_sv$baseline_sv_plotly()
      )
    })


    # ==========================================
    # TABLE OUTPUTS (defined after all modal APIs)
    # ==========================================

    # Table data for SNV/Indel data - always show top 50 with curated rows
    # pinned to the top.
    snv_table_data <- shiny$reactive({
      df <- gds_data()
      if (is.null(df) || nrow(df) == 0) {
        return(data.frame(Message = "No SNV/Indel data loaded"))
      }

      # Ensure VariantKey exists in df and aligns with plot keys
      if (!"VariantKey" %in% names(df)) {
        df$VariantKey <- build_variant_key(df)
      }


      # Map current curation state onto all visible variants
      states <- modal_api$states()
      states_class <- character(0)
      if (!is.null(states) && length(states) > 0) {
        states_class <- vapply(states, function(x) {
          if (is.list(x) && !is.null(x$Class)) x$Class else NA_character_
        }, character(1))
      }

      df$Classification <- vapply(
        df$VariantKey,
        function(k) {
          val <- states_class[k]
          if (is.null(val) || is.na(val) || !nzchar(val)) {
            "Unselected"
          } else {
            as.character(val)
          }
        },
        character(1)
      )

      priority_order <- c("High Impact" = 1L, "Potential Candidate" = 2L, "Discard" = 3L)
      df$CurationPriority <- unname(priority_order[df$Classification])
      df$CurationPriority[is.na(df$CurationPriority)] <- 999L
      df$IsCuratedFlag <- ifelse(df$CurationPriority < 999L, 1L, 0L)

      impact_numeric <- suppressWarnings(as.numeric(df$IMPACT_Score))
      impact_numeric[is.na(impact_numeric)] <- -Inf
      df$ImpactNumeric <- impact_numeric

      ord <- order(-df$IsCuratedFlag, df$CurationPriority, -df$ImpactNumeric)
      df_sorted <- df[ord, , drop = FALSE]
      n_keep <- min(50L, nrow(df_sorted))
      df_top <- df_sorted[seq_len(n_keep), , drop = FALSE]

      cols_to_remove <- c("Shape")
      df_top <- df_top[, setdiff(names(df_top), cols_to_remove), drop = FALSE]

      preferred_order <- c(
        "VarInfo",
        "Classification",
        "IMPACT_Score",
        "Tier",
        "Genes",
        "REF_dosage",
        "ALT_dosage",
        "ClinVar",
        "ClinVar_Disease",
        "Bravo_AF"
      )
      ordered_cols <- c(intersect(preferred_order, names(df_top)), setdiff(names(df_top), preferred_order))
      df_top <- df_top[, ordered_cols, drop = FALSE]

      if ("IMPACT_Score" %in% names(df_top)) {
        df_top$IMPACT_Score <- suppressWarnings(as.numeric(df_top$IMPACT_Score))
      }

      df_top
    })

    output$snv_table <- DT$renderDT({
      df <- snv_table_data()
      if (is.null(df) || nrow(df) == 0) {
        return(DT$datatable(
          data.frame(Message = "No SNV/Indel data loaded"),
          rownames = FALSE,
          options = list(dom = "t", paging = FALSE, searching = FALSE),
          class = "compact stripe hover"
        ))
      }

      if (identical(names(df), "Message") && ncol(df) == 1L) {
        return(DT$datatable(
          df,
          rownames = FALSE,
          options = list(dom = "t", paging = FALSE, searching = FALSE),
          class = "compact stripe hover"
        ))
      }

      varinfo_idx <- match("VarInfo", names(df)) - 1L
      hidden <- c("VariantKey", "IsCuratedFlag", "CurationPriority", "ImpactNumeric")
      hidden_idx <- match(intersect(hidden, names(df)), names(df)) - 1L

      column_defs <- list()
      if (length(hidden_idx) > 0) {
        column_defs <- c(column_defs, list(list(targets = hidden_idx, visible = FALSE)))
      }
      if (!is.na(varinfo_idx)) {
        column_defs <- c(column_defs, list(
          list(
            targets = varinfo_idx,
            width = "180px",
            className = "dt-body-nowrap",
            render = DT$JS(
              "function(data, type, row, meta) {\n                if (type !== 'display') return data;\n                var txt = (data === null || data === undefined) ? '' : String(data);\n                var esc = $('<div/>').text(txt).html();\n                return '<span class=\"dt-truncate-varinfo\" title=\"' + esc + '\">' + esc + '</span>';\n              }"
            )
          )
        ))
      }

      snv_dt <- DT$datatable(
        df,
        rownames = FALSE,
        selection = "single",
        filter = "none",
        options = list(
          pageLength = 10,
          lengthMenu = c(10, 25, 50),
          scrollX = TRUE,
          autoWidth = TRUE,
          dom = "tip",
          order = list(),
          initComplete = DT$JS("function() { this.api().columns.adjust(); }"),
          columnDefs = if (length(column_defs) > 0) column_defs else NULL,
          rowCallback = if ("IsCuratedFlag" %in% names(df)) {
            DT$JS(sprintf(
              "function(row, data, displayNum, displayIndex, dataIndex) {\n                $('td', row).each(function() {\n                  var text = $(this).text();\n                  if (text) this.title = text;\n                });\n                if (parseInt(data[%d], 10) === 1) {\n                  $(row).addClass('snv-curated-row');\n                } else {\n                  $(row).removeClass('snv-curated-row');\n                }\n              }",
              match("IsCuratedFlag", names(df)) - 1L
            ))
          } else {
            tooltip_row_callback
          }
        ),
        class = "compact stripe hover cell-border"
      )

      if ("IMPACT_Score" %in% names(df)) {
        snv_dt <- DT$formatRound(snv_dt, columns = "IMPACT_Score", digits = 2)
      }

      snv_dt
    }, server = FALSE)

    shiny$observeEvent(input$snv_table_rows_selected, {
      df <- snv_table_data()
      if (is.null(df) || nrow(df) == 0 || !"VariantKey" %in% names(df)) {
        return()
      }

      selected_idx <- input$snv_table_rows_selected
      if (is.null(selected_idx) || length(selected_idx) == 0) {
        return()
      }

      selected_idx <- selected_idx[[1]]
      if (is.na(selected_idx) || selected_idx < 1 || selected_idx > nrow(df)) {
        return()
      }

      variant_key <- as.character(df$VariantKey[selected_idx])
      if (!nzchar(variant_key)) {
        return()
      }

      try(
        session$sendCustomMessage("switch_to_plot", list(id = session$ns("main_pivot"))),
        silent = TRUE
      )

      modal_api$show_variant_modal(variant_key)
    }, ignoreInit = TRUE)

    # Table data for SV table - show all variants, with curated rows first
    # and the remainder ordered by ACMG class and size.
    sv_table_data <- shiny$reactive({
      sv_fp <- NULL
      if (!is.null(sample_input_data) && !is.null(sample_input_data$sample_file_paths)) {
        paths <- tryCatch(sample_input_data$sample_file_paths(), error = function(e) NULL)
        if (!is.null(paths) && !is.null(paths$sv)) sv_fp <- paths$sv
      }

      if (is.null(sv_fp) || !nzchar(sv_fp) || !file.exists(sv_fp)) {
        return(data.frame(Message = "No SV file available for this sample"))
      }

      df <- tryCatch(plot_sv$load_sv_data(sv_fp), error = function(e) NULL)
      if (is.null(df) || nrow(df) == 0) {
        return(data.frame(Message = "No SV data loaded"))
      }

      # Get curated variant states (returns a named list of lists)
      states <- sv_modal_api$states()
      if (!("AnnotSV_ID" %in% names(df))) {
        return(data.frame(Message = "SV data missing AnnotSV_ID column"))
      }

      states_class <- character(0)
      if (!is.null(states) && length(states) > 0) {
        states_class <- vapply(states, function(x) {
          if (is.list(x) && !is.null(x$Class)) x$Class else NA_character_
        }, character(1))
      }

      df$Classification <- vapply(
        as.character(df$AnnotSV_ID),
        function(k) {
          val <- states_class[paste0("SV_", k)]
          if (length(val) == 0 || is.null(val) || is.na(val) || !nzchar(val)) {
            "Unselected"
          } else {
            as.character(val)
          }
        },
        character(1)
      )

      df$IsCuratedFlag <- ifelse(df$Classification != "Unselected", 1L, 0L)
      df$AcmgNumeric <- suppressWarnings(as.numeric(as.character(df$ACMG_class)))
      df$AcmgNumeric[is.na(df$AcmgNumeric)] <- -Inf
      df$SizeNumeric <- suppressWarnings(abs(as.numeric(as.character(df$SV_length))))
      if (all(is.na(df$SizeNumeric)) && all(c("Start", "End") %in% names(df))) {
        df$SizeNumeric <- suppressWarnings(abs(as.numeric(df$End) - as.numeric(df$Start)))
      }
      df$SizeNumeric[is.na(df$SizeNumeric)] <- -Inf

      df_sorted <- df[order(-df$IsCuratedFlag, -df$AcmgNumeric, -df$SizeNumeric), , drop = FALSE]

      preferred_order <- c(
        "AnnotSV_ID",
        "Classification",
        "SV_chrom",
        "Gene_name",
        "Gene_count",
        "ACMG_class",
        "AnnotSV_ranking_criteria"
      )
      ordered_cols <- c(
        intersect(preferred_order, names(df_sorted)),
        setdiff(names(df_sorted), preferred_order)
      )

      df_sorted[, ordered_cols, drop = FALSE]
    })

    truncate_text <- function(x, max_chars = 36) {
      x <- as.character(x)
      x[is.na(x)] <- ""
      too_long <- nchar(x) > max_chars
      x[too_long] <- paste0(substr(x[too_long], 1, max_chars - 3), "...")
      x
    }

    tooltip_row_callback <- DT$JS(
      "function(row, data, displayNum, displayIndex, dataIndex) {\n        $('td', row).each(function() {\n          var text = $(this).text();\n          if (text) this.title = text;\n        });\n      }"
    )

    output$sv_table <- DT$renderDT({
      df <- sv_table_data()
      if (is.null(df) || nrow(df) == 0) {
        return(DT$datatable(
          data.frame(Message = "No SV data loaded"),
          rownames = FALSE,
          options = list(dom = "t", paging = FALSE, searching = FALSE),
          class = "compact stripe hover"
        ))
      }

      if (identical(names(df), "Message") && ncol(df) == 1L) {
        return(DT$datatable(
          df,
          rownames = FALSE,
          options = list(dom = "t", paging = FALSE, searching = FALSE),
          class = "compact stripe hover"
        ))
      }

      display_df <- df

      annotsv_id_idx <- match("AnnotSV_ID", names(display_df)) - 1L
      gene_name_idx <- match("Gene_name", names(display_df)) - 1L
      rank_criteria_idx <- match("AnnotSV_ranking_criteria", names(display_df)) - 1L
      hidden <- c("IsCuratedFlag", "AcmgNumeric", "SizeNumeric")
      hidden_idx <- match(intersect(hidden, names(display_df)), names(display_df)) - 1L

      column_defs <- list()
      if (length(hidden_idx) > 0) {
        column_defs <- c(column_defs, list(list(targets = hidden_idx, visible = FALSE)))
      }
      if (!is.na(annotsv_id_idx)) {
        column_defs <- c(column_defs, list(
          list(
            targets = annotsv_id_idx,
            width = "220px",
            className = "dt-body-nowrap"
          )
        ))
      }
      if (!is.na(gene_name_idx)) {
        column_defs <- c(column_defs, list(
          list(
            targets = gene_name_idx,
            width = "120px",
            className = "dt-body-nowrap"
          )
        ))
      }
      if (!is.na(rank_criteria_idx)) {
        column_defs <- c(column_defs, list(
          list(
            targets = rank_criteria_idx,
            width = "180px",
            className = "dt-body-nowrap"
          )
        ))
      }

      DT$datatable(
        display_df,
        rownames = FALSE,
        selection = "single",
        filter = "none",
        options = list(
          pageLength = 10,
          lengthMenu = c(10, 25, 50),
          scrollX = TRUE,
          autoWidth = TRUE,
          dom = "tip",
          order = list(),
          initComplete = DT$JS("function() { this.api().columns.adjust(); }"),
          columnDefs = if (length(column_defs) > 0) column_defs else NULL,
          rowCallback = if ("Type" %in% names(df)) {
            DT$JS(sprintf(
              "function(row, data, displayNum, displayIndex, dataIndex) {\n                $('td', row).each(function() {\n                  var text = $(this).text();\n                  if (text) this.title = text;\n                });\n                var type = String(data[%d] || '').toLowerCase();\n                $(row).removeClass('sv-deletion sv-duplication sv-insertion sv-inversion sv-translocation sv-other');\n                if (type === 'del' || type === 'deletion') {\n                  $(row).addClass('sv-deletion');\n                } else if (type === 'dup' || type === 'duplication') {\n                  $(row).addClass('sv-duplication');\n                } else if (type === 'ins' || type === 'insertion') {\n                  $(row).addClass('sv-insertion');\n                } else if (type === 'inv' || type === 'inversion') {\n                  $(row).addClass('sv-inversion');\n                } else if (type === 'tra' || type === 'translocation') {\n                  $(row).addClass('sv-translocation');\n                } else {\n                  $(row).addClass('sv-other');\n                }\n              }",
              match("Type", names(df)) - 1L
            ))
          } else {
            tooltip_row_callback
          }
        ),
        class = "compact stripe hover cell-border"
      )
    }, server = FALSE)

    shiny$observeEvent(input$sv_table_rows_selected, {
      df <- sv_table_data()
      if (is.null(df) || nrow(df) == 0 || !"AnnotSV_ID" %in% names(df)) {
        return()
      }

      selected_idx <- input$sv_table_rows_selected
      if (is.null(selected_idx) || length(selected_idx) == 0) {
        return()
      }

      selected_idx <- selected_idx[[1]]
      if (is.na(selected_idx) || selected_idx < 1 || selected_idx > nrow(df)) {
        return()
      }

      sv_id <- as.character(df$AnnotSV_ID[selected_idx])
      if (!nzchar(sv_id)) {
        return()
      }

      # Ensure the Plot pivot is surfaced so the modal (rendered there)
      # becomes visible. Send a client message that clicks the Plot tab.
      try(
        session$sendCustomMessage("switch_to_plot", list(id = session$ns("main_pivot"))),
        silent = TRUE
      )

      sv_modal_api$show_sv_modal(sv_id)
    }, ignoreInit = TRUE)

    # Table data for CNV data - always show top 50 with curated rows
    # pinned to the top, then QC Passed, then size.
    cnv_table_data <- shiny$reactive({
      cnv_fp <- NULL
      if (!is.null(sample_input_data) && !is.null(sample_input_data$sample_file_paths)) {
        paths <- tryCatch(sample_input_data$sample_file_paths(), error = function(e) NULL)
        if (!is.null(paths) && !is.null(paths$cnv)) cnv_fp <- paths$cnv
      }

      if (is.null(cnv_fp) || !nzchar(cnv_fp) || !file.exists(cnv_fp)) {
        return(data.frame(Message = "No CNV file available for this sample"))
      }

      df <- tryCatch(plot_cnv$load_cnv_data(cnv_fp), error = function(e) NULL)
      if (is.null(df) || nrow(df) == 0) {
        return(data.frame(Message = "No CNV data loaded"))
      }

      if (!("ID" %in% names(df))) {
        return(data.frame(Message = "CNV data missing ID column"))
      }

      states <- cnv_modal_api$states()
      states_class <- character(0)
      if (!is.null(states) && length(states) > 0) {
        states_class <- vapply(states, function(x) {
          if (is.list(x) && !is.null(x$Class)) x$Class else NA_character_
        }, character(1))
      }

      df$Classification <- vapply(
        as.character(df$ID),
        function(k) {
          val <- states_class[paste0("CNV_", k)]
          if (is.null(val) || is.na(val) || !nzchar(val)) {
            "Unselected"
          } else {
            as.character(val)
          }
        },
        character(1)
      )

      df$IsCuratedFlag <- ifelse(df$Classification != "Unselected", 1L, 0L)
      df$QcPassFlag <- ifelse(as.character(df$QC) == "Passed", 1L, 0L)
      df$SizeNumeric <- suppressWarnings(as.numeric(df$Size))
      df$SizeNumeric[is.na(df$SizeNumeric)] <- -Inf

      df_sorted <- df[order(-df$IsCuratedFlag, -df$QcPassFlag, -df$SizeNumeric), , drop = FALSE]
      n_keep <- min(50L, nrow(df_sorted))
      df_top <- df_sorted[seq_len(n_keep), , drop = FALSE]

      df_top
    })

    output$cnv_table <- DT$renderDT({
      df <- cnv_table_data()
      if (is.null(df) || nrow(df) == 0) {
        return(DT$datatable(
          data.frame(Message = "No CNV data loaded"),
          rownames = FALSE,
          options = list(dom = "t", paging = FALSE, searching = FALSE),
          class = "compact stripe hover"
        ))
      }

      if (identical(names(df), "Message") && ncol(df) == 1L) {
        return(DT$datatable(
          df,
          rownames = FALSE,
          options = list(dom = "t", paging = FALSE, searching = FALSE),
          class = "compact stripe hover"
        ))
      }

      DT$datatable(
        df,
        rownames = FALSE,
        selection = "single",
        filter = "none",
        options = list(
          pageLength = 10,
          lengthMenu = c(10, 25, 50),
          scrollX = TRUE,
          autoWidth = TRUE,
          dom = "tip",
          order = list(),
          initComplete = DT$JS("function() { this.api().columns.adjust(); }"),
          rowCallback = if (all(c("IsCuratedFlag") %in% names(df))) {
            DT$JS(sprintf(
              "function(row, data, displayNum, displayIndex, dataIndex) {\n                $('td', row).each(function() {\n                  var text = $(this).text();\n                  if (text) this.title = text;\n                });\n                var curated = parseInt(data[%d], 10) === 1;\n                var type = String(data[%d] || '').toLowerCase();\n                $(row).removeClass('cnv-curated-dup cnv-curated-del cnv-dup cnv-del');\n                if (type === 'dup' || type === 'duplication') {\n                  $(row).addClass(curated ? 'cnv-curated-dup' : 'cnv-dup');\n                } else if (type === 'del' || type === 'deletion') {\n                  $(row).addClass(curated ? 'cnv-curated-del' : 'cnv-del');\n                }\n              }",
              match("IsCuratedFlag", names(df)) - 1L,
              match("Type", names(df)) - 1L
            ))
          } else {
            tooltip_row_callback
          },
          columnDefs = {
            hidden <- c("Classification", "IsCuratedFlag", "QcPassFlag", "SizeNumeric")
            hidden_idx <- match(intersect(hidden, names(df)), names(df)) - 1L
            if (length(hidden_idx) > 0) {
              list(list(targets = hidden_idx, visible = FALSE))
            } else {
              NULL
            }
          }
        ),
        class = "compact stripe hover cell-border"
      )
    }, server = FALSE)

    shiny$observeEvent(input$cnv_table_rows_selected, {
      df <- cnv_table_data()
      if (is.null(df) || nrow(df) == 0 || !"ID" %in% names(df)) {
        return()
      }

      selected_idx <- input$cnv_table_rows_selected
      if (is.null(selected_idx) || length(selected_idx) == 0) {
        return()
      }

      selected_idx <- selected_idx[[1]]
      if (is.na(selected_idx) || selected_idx < 1 || selected_idx > nrow(df)) {
        return()
      }

      cnv_id <- as.character(df$ID[selected_idx])
      if (!nzchar(cnv_id)) {
        return()
      }

      try(
        session$sendCustomMessage("switch_to_plot", list(id = session$ns("main_pivot"))),
        silent = TRUE
      )

      cnv_modal_api$show_cnv_modal(cnv_id)
    }, ignoreInit = TRUE)

    # Build GDS plot (and capture y-range) via logic module
    gds_plot_bundle <- shiny$reactive({
      df <- gds_data()
      plot_gds$build_gds_plotly(
        df = df,
        selected_chr = selected_chr(),
        dynamic_y = dynamic_y(),
        jitter_height = jitter_h(),
        fields = tooltip_fields(),
        variant_states = modal_api$states()
      )
    })

    # Combine 3 subplots and apply final layout via logic module
    # Register a stable source id so plotly_click events are tied to this plot
    source_id <- "combined_main"


    p_combined <- shiny$eventReactive(
      list(sv_plot(), cnv_plot(), gds_plot_bundle(), selected_chr()),
      {
        combine_plots(
          sv_plot = sv_plot(),
          cnv_plot = cnv_plot(),
          gds = gds_plot_bundle(),
          selected_chr = selected_chr(),
          source = source_id
        )
      }
    )

    output$combinedPlot <- renderPlotly({
      sample_name <- tryCatch(sample_id(), error = function(e) NULL)
      chr_name <- tryCatch(selected_chr(), error = function(e) NULL)

      export_name <- paste(
        c(
          "impact-vis",
          if (!is.null(sample_name) && nzchar(sample_name)) sample_name,
          if (!is.null(chr_name) && nzchar(chr_name)) paste0("chr-", chr_name),
          Sys.Date()
        ),
        collapse = "_"
      )

      export_name <- gsub("[^A-Za-z0-9_-]+", "-", export_name)

      config(
        p_combined(),
        displaylogo = FALSE,
        toImageButtonOptions = list(
          format = "png",
          filename = export_name,
          scale = 4
        )
      )
    })


    # Track last processed click to avoid re-triggering modal on redraw
    last_click_key <- shiny$reactiveVal(NULL)


    # observe plotly clicks and forward to modal

    shiny$observe({
      # Read events from the registered combined plot source
      click <- event_data("plotly_click", source = source_id)
      if (is.null(click) || length(click) == 0) {
        return()
      }

      vkey <- NULL
      if (!is.null(click$key)) {
        vkey <- as.character(if (is.list(click$key)) click$key[[1]] else click$key)
      } else if (!is.null(click$pointNumber)) {
        df <- gds_data()
        if (!is.null(df) && "VariantKey" %in% names(df)) {
          idx <- as.integer(click$pointNumber) + 1L
          if (idx >= 1 && idx <= nrow(df)) vkey <- df$VariantKey[idx]
        }
      }


      # If key is NA or empty, try to resolve from CNV data by matching point x/y
      if ((is.null(vkey) || !nzchar(vkey)) && !is.null(click$key)) {
        vkey <- as.character(click$key)
      }

      # Determine if click corresponds to a CNV row (match ID) or is on the CNV row by position
      is_cnv_click <- FALSE
      # Load CNV file (minimal, fail visibly) and try direct ID match first
      paths <- tryCatch(sample_input_data$sample_file_paths(), error = function(e) NULL)
      cnv_fp <- NULL
      if (!is.null(paths) && !is.null(paths$cnv)) cnv_fp <- paths$cnv
      if (!is.null(cnv_fp) && nzchar(cnv_fp) && file.exists(cnv_fp)) {
        cnv_df <- tryCatch(plot_cnv$load_cnv_data(cnv_fp), error = function(e) data.frame())
        if (is.null(cnv_df)) cnv_df <- data.frame()
      } else {
        cnv_df <- data.frame()
      }

      if (!is.null(cnv_df) && nrow(cnv_df) > 0) {
        # direct key match (ID) — preferred
        if (!is.null(vkey) && nzchar(vkey) && any(as.character(cnv_df$ID) == as.character(vkey))) {
          is_cnv_click <- TRUE
        } else {
          # fallback: compute cum_position only when needed for nearest-x matching
          click_y <- NULL
          try(
            {
              if (!is.null(click$y)) click_y <- click$y
            },
            silent = TRUE
          )

          if (!is.null(click_y) && (
            identical(as.character(click_y), "CNVs") ||
            grepl(
              "CNV",
              as.character(click_y),
              ignore.case = TRUE
            )
          )) {
            # compute cum_position if absent
            if (!"cum_position" %in% names(cnv_df)) {
              chr_len_df <- tryCatch(
                plot_gds$chr_lengths(),
                error = function(e) NULL
              )
              if (!is.null(chr_len_df) &&
                "Chromosome" %in% names(chr_len_df) &&
                "cum_start" %in% names(chr_len_df)) {
                if (!"Chr" %in% names(cnv_df) &&
                  "Chromosome" %in% names(cnv_df)) {
                  cnv_df$Chr <- cnv_df$Chromosome
                }
                cnv_df <- merge(
                  cnv_df,
                  chr_len_df,
                  by.x = "Chr",
                  by.y = "Chromosome",
                  all.x = TRUE
                )
                cnv_df$cum_position <- (cnv_df$Midpoint / 1e6) +
                  cnv_df$cum_start
              } else {
                cnv_df$cum_position <- cnv_df$Midpoint / 1e6
                cnv_df$cum_start <- 0
              }
            }
            click_x <- as.numeric(click$x)

            if (!is.na(click_x)) {
              dists <- abs(as.numeric(cnv_df$cum_position) - click_x)
              i <- which.min(dists)
              if (length(i) == 1 && !is.na(i)) {
                vkey <- as.character(cnv_df$ID[i])
                is_cnv_click <- TRUE
              }
            }
          }
        }
      }


      # Only trigger modal if this is a new click
      if (is_cnv_click) {
        # Use CNV modal; persist under CNV_<ID> key
        cnv_modal_api$show_cnv_modal(vkey)
        last_click_key(paste0("CNV_", vkey))
      } else {
        # If click corresponds to an SV row (AnnotSV_ID or SV_<id>), prefer SV modal
        is_sv_click <- FALSE
        if (!is.null(vkey) && nzchar(vkey)) {
          # attempt to match an SV id in sv data
          paths <- tryCatch(sample_input_data$sample_file_paths(), error = function(e) NULL)
          sv_fp <- NULL
          if (!is.null(paths) && !is.null(paths$sv)) sv_fp <- paths$sv
          if (!is.null(sv_fp) && nzchar(sv_fp) && file.exists(sv_fp)) {
            sv_df <- tryCatch(plot_sv$load_sv_data(sv_fp), error = function(e) data.frame())
            if (is.null(sv_df)) sv_df <- data.frame()
            if (!is.null(sv_df) && nrow(sv_df) > 0 &&
              "AnnotSV_ID" %in% names(sv_df)) {
              if (any(as.character(sv_df$AnnotSV_ID) ==
                as.character(vkey))) {
                is_sv_click <- TRUE
                sv_modal_api$show_sv_modal(vkey)
                last_click_key(paste0("SV_", vkey))
              } else if (any(paste0("SV_", as.character(
                sv_df$AnnotSV_ID
              )) == as.character(vkey))) {
                is_sv_click <- TRUE
                # strip SV_ prefix for lookup
                raw <- sub("^SV_", "", vkey)
                sv_modal_api$show_sv_modal(raw)
                last_click_key(paste0("SV_", raw))
              }
            }
          }
        }

        if (!is_sv_click) {
          if (!is.null(vkey) && nzchar(vkey) && !identical(vkey, last_click_key())) {
            last_click_key(vkey)
            modal_api$show_variant_modal(vkey)
          }
        }
      }
    })

    list(
      gds_data = gds_data,
      snv_states = modal_api$states,
      sv_states = sv_modal_api$states,
      cnv_states = cnv_modal_api$states
    )
  })
}
