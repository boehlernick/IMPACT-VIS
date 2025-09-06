box::use(
  shiny[div, NS, tagList, observeEvent, reactiveVal, reactive, moduleServer],
  shiny.react[renderReact, reactOutput],
  sf = shiny.fluent,
)

#' Variant modal UI/server module
#' Provides a modal dialog to view and classify a variant and persist per-sample annotations
ui <- function(id) {
  ns <- NS(id)
  tagList(
    reactOutput(ns("modal"))
  )
}

server <- function(id, sample_id, get_variant_info, data_dir = reactive(NULL)) {
  moduleServer(id, function(input, output, session) {
    current <- reactiveVal(NULL)
    modalVisible <- reactiveVal(FALSE)
    states_reactive <- reactiveVal(list())
    
    rds_path <- reactive({
      sid <- sample_id()
      if (is.null(sid) || !nzchar(sid)) return(NULL)
      dir <- NULL
      if (!is.null(data_dir) && !is.null(data_dir())) dir <- data_dir()
      if (is.null(dir) || !nzchar(dir)) dir <- file.path(getwd(), "app", "data")
      if (!dir.exists(dir)) try(dir.create(dir, recursive = TRUE), silent = TRUE)
      file.path(dir, paste0(sid, "_variant_states.rds"))
    })
    
    load_states <- function() {
      p <- rds_path()
      if (is.null(p) || !base::file.exists(p)) return(list())
      tryCatch(base::readRDS(p), error = function(e) list())
    }
    
    save_states <- function(states) {
      p <- rds_path()
      if (is.null(p)) return(FALSE)
      tryCatch({ base::saveRDS(states, p); TRUE }, error = function(e) FALSE)
    }
    
    show_variant_modal <- function(variant_key) {
      info <- get_variant_info()
      if (is.null(info) || nrow(info) == 0) return()
      row <- info[info$VariantKey == variant_key, , drop = FALSE]
      if (nrow(row) == 0) return()
      states <- load_states()
      existing <- states[[variant_key]]
      current(list(
        key = variant_key,
        row = row,
        class_choice = if (!is.null(existing$Class)) existing$Class else "Unselected",
        note_text   = if (!is.null(existing$Note))  existing$Note  else ""
      ))
      modalVisible(TRUE)
    }
    
    session$userData$show_variant_modal <- show_variant_modal
    
    output$modal <- renderReact({
      ns <- session$ns
      cur <- current()
      if (is.null(cur)) return(NULL)
      
      states <- load_states()
      selected <- if (!is.null(cur$key) && !is.null(states[[cur$key]]$Class)) {
        states[[cur$key]]$Class
      } else {
        cur$class_choice
      }
      
      # Tooltip labels to always display in the modal (matches tooltip_ui)
      tooltip_labels <- c(
        "VarInfo", "Genes", "Chromosome", "Position", "IMPACT Score",
        "IMPACT Calculation", "ClinVar", "REF", "ALT", "Bravo AF",
        "ALoFT Prediction", "ALoFT Score"
      )
      
      # Helper: find a column in the row for a friendly label using common name forms
      get_field_value <- function(lbl, row) {
        if (is.null(row) || ncol(row) == 0) return("")
        # candidate column names to try
        candidates <- c(lbl, gsub(" ", "_", lbl), gsub(" ", ".", lbl), gsub(" ", "", lbl))
        names_row <- names(row)
        found <- intersect(candidates, names_row)
        if (length(found) == 0L) {
          # case-insensitive fallback
          lower_names <- tolower(names_row)
          i <- match(tolower(lbl), lower_names)
          if (!is.na(i)) return(as.character(row[[i]]))
          return("")
        }
        val <- row[[found[1]]]
        if (is.factor(val)) val <- as.character(val)
        if (is.null(val) || length(val) == 0) return("")
        as.character(val)
      }
      
      # --- Build label:value rows rendered as a two-column CSS grid -------------
      sty <- htmltools::tags$style(htmltools::HTML("
        .vm-grid {
          display: grid;
          grid-template-columns: max-content 1fr;
          column-gap: 12px;
          row-gap: 8px;
          align-items: start;
        }
        .vm-label { font-weight: 600; white-space: nowrap; }
        .vm-value { overflow-wrap: anywhere; }
        .vm-value a { text-decoration: none; }
      "))
      
      mk_info_row <- function(lbl) {
        val <- get_field_value(lbl, cur$row)
        value_node <- if (identical(lbl, "VarInfo") && nzchar(val)) {
          url <- paste0(
            "https://favor.genohub.org/hg38/variant/",
            utils::URLencode(val, reserved = TRUE),
            "/summary/basic"
          )
          htmltools::tags$a(href = url, target = "_blank", rel = "noopener noreferrer", val)
        } else {
          if (nzchar(val)) val else "(missing)"
        }
        list(
          htmltools::tags$div(class = "vm-label", paste0(lbl, ":")),
          htmltools::tags$div(class = "vm-value", value_node)
        )
      }
      
      info_cells <- base::do.call(c, lapply(tooltip_labels, mk_info_row))
      
      sf$Modal(
        isOpen = modalVisible(),
        isBlocking = FALSE,
        topOffsetFixed = TRUE,
        styles = list(
          main = list(
            minWidth = 720,
            maxWidth = "92vw"
          )
        ),
        sf$Stack(
          tokens = list(padding = "12px", childrenGap = "10px"),
          
          # Header row
          div(
            style = list(display = "flex"),
            sf$Text(paste0("Variant: ", cur$key), variant = "large"),
            div(style = list(flexGrow = 1)),
            sf$IconButton.shinyInput(ns("hide_modal"), iconProps = list(iconName = "Cancel"))
          ),
          
          # Info section as two-column grid: "Label: value" per row
          tagList(
            sty,
            htmltools::tags$div(class = "vm-grid", info_cells)
          ),
          
          # Classification dropdown
          sf$Dropdown.shinyInput(
            ns("class"),
            options = list(
              list(key = "Unselected", text = "Unselected"),
              list(key = "High Impact", text = "High Impact"),
              list(key = "Potential Candidate", text = "Potential Candidate"),
              list(key = "Discard", text = "Discard")
            ),
            selectedKey = selected
          ),
          
          # Notes
          sf$TextField.shinyInput(ns("note"), value = cur$note_text, multiline = TRUE, rows = 6),
          
          # Footer buttons
          div(
            style = list(display = "flex", justifyContent = "flex-end"),
            sf$PrimaryButton.shinyInput(ns("save"), text = "Save"),
            sf$DefaultButton.shinyInput(ns("cancel"), text = "Cancel", style = list(marginLeft = "8px"))
          )
        )
      )
    })
    
    observeEvent(input$hide_modal, { modalVisible(FALSE) })
    observeEvent(input$cancel,    { modalVisible(FALSE) })
    
    observeEvent(input$save, {
      cur <- current()
      if (is.null(cur)) return()
      key <- cur$key
      states <- load_states()
      
      chosen <- NULL
      if (!is.null(input$class)) {
        if (is.list(input$class) && !is.null(input$class$selectedKey)) {
          chosen <- input$class$selectedKey
        } else {
          chosen <- input$class
        }
      }
      
      states[[key]] <- list(
        VariantKey = key,
        Class      = ifelse(is.null(chosen) || identical(chosen, ""), "Unselected", chosen),
        Note       = ifelse(is.null(input$note), "", input$note),
        saved_at   = Sys.time()
      )
      
      ok <- save_states(states)
      states_reactive(load_states())
      modalVisible(FALSE)
    })
    
    observeEvent(sample_id(), {
      states_reactive(load_states())
    }, ignoreInit = FALSE)
    
    list(
      show_variant_modal = show_variant_modal,
      states = states_reactive
    )
  })
}
