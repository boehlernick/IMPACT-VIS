# ─────────────────────────────────────────────────────────────────────────────
# File: app/view/main_panel.R
# Main panel UI: shows combined plot and data preview table.
# ─────────────────────────────────────────────────────────────────────────────
box::use(
  plotly[event_data, plotlyOutput, renderPlotly],
  shiny[NS, moduleServer, reactive, reactiveVal, req, renderTable, tableOutput,
  tagList, withProgress, incProgress, observe, observeEvent],
  sf = shiny.fluent,
  utils[head]
)

box::use(
  app/logic/data_manager,
  app/logic/plot_gds,
  app/view/variant_modal,
  app/logic/plot_cnv[baseline_cnv_plotly, load_cnv_data, build_cnv_plotly],
  app/logic/plot_sv[baseline_sv_plotly],
  app/logic/plot_combine[combine_plots],
)

#' @export
ui <- function(id) {
  ns <- NS(id)
  sf$Stack(
    sf$Pivot(
      sf$PivotItem(
        headerText = "Plot",
        tagList(
          plotlyOutput(ns("combinedPlot"), height = "600px"),
          # variant modal UI reactOutput is rendered here
          variant_modal$ui(ns("variant_modal"))
        )
      ),
      sf$PivotItem(
        headerText = "Table",
        tableOutput(ns("data_preview"))
      )
    )
  )
}

#' @export
server <- function(
    id,
    sample_input_data,
    plot_settings_data = NULL,
    filters_data = NULL,
    tooltip_data = NULL
) {
  moduleServer(id, function(input, output, session) {

    # Load GDS data reactively (delegates to data_manager)
    gds_data <- reactive({
      gds_path <- sample_input_data$gds_path()
      if (is.null(gds_path) || !is.character(gds_path) || !nzchar(gds_path)) return(NULL)

      numVariants <- 1000L
      if (!is.null(plot_settings_data)) {
        nv <- plot_settings_data$numVariants()
        if (!is.null(nv) && !isTRUE(is.na(nv))) numVariants <- nv
      }

      withProgress(message = "Loading data...", value = 0, {
        incProgress(0.2)
        fl_list <- if (!is.null(filters_data) && !is.null(filters_data$active_filters)) {
          filters_data$active_filters()
        } else list()

        bravo_val <- if (!is.null(filters_data) && !is.null(filters_data$bravo_af)) {
          filters_data$bravo_af()
        } else NULL

        result <- data_manager$load_gds_data(
          gds_path,
          num_variants = numVariants,
          filters = fl_list,
          bravo_thresh = bravo_val
        )
        incProgress(1)
        result
      })
    })

    # Table preview
    output$data_preview <- renderTable({
      req(gds_data())
      head(gds_data())
    })

    # Reactive settings from external modules
    selected_chr <- reactive({
      if (is.null(plot_settings_data)) "All" else plot_settings_data$chromosome()
    })
    dynamic_y <- reactive({
      if (is.null(plot_settings_data)) FALSE else plot_settings_data$dynamic_y_axis()
    })
    jitter_h <- reactive({
      if (is.null(plot_settings_data)) 0.5 else plot_settings_data$jitter_height()
    })
    tooltip_fields <- reactive({
      if (!is.null(tooltip_data) && !is.null(tooltip_data$selected)) {
        tooltip_data$selected()
      } else {
        c("VarInfo", "Genes", "Chromosome", "Position",
          "IMPACT Score", "ClinVar", "REF", "ALT", "Bravo AF")
      }
    })

  # Baseline upper panels (static for now)
  # CNV plot: replace baseline with loaded sample CNVs when available
  cnv_plot <- reactive({
    paths <- sample_input_data$sample_file_paths()
    cnv_fp <- NULL
    if (!is.null(paths) && !is.null(paths$cnv)) cnv_fp <- paths$cnv
    if (is.null(cnv_fp) || !file.exists(cnv_fp)) {
      if (!is.null(sample_input_data$set_cnv_status)) sample_input_data$set_cnv_status("missing")
      return(baseline_cnv_plotly())
    }

    cnv_df <- tryCatch(load_cnv_data(cnv_fp), error = function(e) {
      if (!is.null(sample_input_data$set_cnv_status)) sample_input_data$set_cnv_status("malformed")
      NULL
    })
    if (is.null(cnv_df) || nrow(cnv_df) == 0) {
      # could be an empty/malformed file
      if (!is.null(sample_input_data$set_cnv_status)) sample_input_data$set_cnv_status("malformed")
      return(baseline_cnv_plotly())
    }
    if (!is.null(sample_input_data$set_cnv_status)) sample_input_data$set_cnv_status("present")

  # attempt to supply chr length df to build nicer All-genome view
  chr_len_df <- tryCatch(plot_gds$chr_lengths(), error = function(e) NULL)
  # build plotly; if something fails, fall back to baseline
  tryCatch(build_cnv_plotly(cnv_df, chr_len_df, selected_chr = selected_chr()),
       error = function(e) baseline_cnv_plotly())
  })
  sv_plot  <- baseline_sv_plotly()

    # Notify user if CNV file missing or malformed. Only notify once per sample selection.
    last_sample_notified <- reactiveVal(NULL)
    observeEvent({ sample_input_data$sample_file_paths(); sample_input_data$cnv_status() }, {
      paths <- sample_input_data$sample_file_paths()
      samp <- NULL
      if (!is.null(paths) && !is.null(paths$snv)) samp <- basename(paths$snv)
      status <- tryCatch(sample_input_data$cnv_status(), error = function(e) NULL)
      if (is.null(samp) || identical(samp, last_sample_notified())) return()
      if (!is.null(status) && nzchar(status) && !identical(status, "present")) {
        msg <- switch(status,
          missing = "No CNV file found for the selected sample; showing baseline CNV plot.",
          malformed = "CNV file present but could not be parsed; showing baseline CNV plot.",
          "CNV status: unknown"
        )
        try(shiny::showNotification(msg, type = "warning", duration = 10), silent = TRUE)
      }
      last_sample_notified(samp)
    }, ignoreNULL = FALSE)

    # Build GDS plot (and capture y-range) via logic module
    # initialize variant modal server; determine a stable sample id (prefer explicit sample_id if provided)
    sample_id <- reactive({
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
    data_dir_reactive <- reactive({
      gp <- tryCatch(sample_input_data$gds_path(), error = function(e) NULL)
      if (is.null(gp) || !nzchar(gp)) return(file.path(getwd(), "app", "data"))
      d <- dirname(gp)
      if (nzchar(d)) d else file.path(getwd(), "app", "data")
    })

    modal_api <- variant_modal$server("variant_modal", sample_id = sample_id, get_variant_info = reactive({
      # ensure VariantKey exists in gds_data
      df <- gds_data()
      if (is.null(df) || nrow(df) == 0) return(data.frame())
      if (!"VariantKey" %in% names(df)) {
        df$REF <- ifelse(is.null(df$REF) | is.na(df$REF), "", as.character(df$REF))
        df$ALT <- ifelse(is.null(df$ALT) | is.na(df$ALT), "", as.character(df$ALT))
        df$VariantKey <- paste0(df$Chromosome, "_", df$Position, "_", df$REF, "_", df$ALT)
      }
      df
    }), data_dir = data_dir_reactive)

    
    # Build GDS plot (and capture y-range) via logic module
    gds_plot_bundle <- reactive({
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
    p_combined <- reactive({
      combine_plots(
  sv_plot = sv_plot,
  cnv_plot = cnv_plot(),
  gds = gds_plot_bundle(),
  selected_chr = selected_chr(),
      )
    })

    output$combinedPlot <- renderPlotly({
      p_combined()
    })
    


    # Track last processed click to avoid re-triggering modal on redraw
    last_click_key <- reactiveVal(NULL)
    
                                  
    # observe plotly clicks and forward to modal
    
    observe({
      click <- event_data("plotly_click")
      if (is.null(click) || length(click) == 0) return()
      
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
      
      
      # Only trigger modal if this is a new click
      if (!is.null(vkey) && nzchar(vkey) && !identical(vkey, last_click_key())) {
        last_click_key(vkey)
        modal_api$show_variant_modal(vkey)
      }
    })
    
    
  })
}