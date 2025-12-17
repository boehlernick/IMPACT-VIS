box::use(
  htmltools[HTML, tags],
  shiny[NS, div, moduleServer, observeEvent, reactive, reactiveVal, tagList],
  sf = shiny.fluent,
  shiny.react[reactOutput, renderReact],
)

box::use(
  app/logic/variant_modal_helpers[get_field_value],
)

#' SV Variant modal UI/server module
ui <- function(id) {
  ns <- NS(id)
  tagList(
    reactOutput(ns("modal"))
  )
}

server <- function(id, sample_id, get_sv_info, data_dir = reactive(NULL)) {
  moduleServer(id, function(input, output, session) {
    current <- reactiveVal(NULL)
    modalVisible <- reactiveVal(FALSE)
    states_reactive <- reactiveVal(list())
    current_class_selection <- reactiveVal("Unselected")

    rds_path <- reactive({
      sid <- sample_id()
      if (is.null(sid) || !nzchar(sid)) {
        return(NULL)
      }
      dir <- NULL
      if (!is.null(data_dir) && !is.null(data_dir())) dir <- data_dir()
      if (is.null(dir) || !nzchar(dir)) dir <- file.path(getwd(), "app", "data")
      if (!dir.exists(dir)) try(dir.create(dir, recursive = TRUE), silent = TRUE)
      file.path(dir, paste0(sid, "_variant_states.rds"))
    })

    load_states <- function() {
      p <- rds_path()
      if (is.null(p) || !file.exists(p)) {
        return(list())
      }
      tryCatch(readRDS(p), error = function(e) list())
    }

    save_states <- function(states) {
      p <- rds_path()
      if (is.null(p)) {
        return(FALSE)
      }
      tryCatch(
        {
          saveRDS(states, p)
          TRUE
        },
        error = function(e) FALSE
      )
    }

    show_sv_modal <- function(sv_id) {
      df <- get_sv_info()
      if (is.null(df) || nrow(df) == 0) {
        return()
      }
      # Accept either AnnotSV_ID or raw ID; try to match
      row <- NULL
      if ("AnnotSV_ID" %in% names(df) && any(as.character(df$AnnotSV_ID) == as.character(sv_id))) {
        row <- df[as.character(df$AnnotSV_ID) == as.character(sv_id), , drop = FALSE]
      } else if ("AnnotSV_ID" %in% names(df) && any(paste0("SV_", as.character(df$AnnotSV_ID)) == as.character(sv_id))) {
        row <- df[paste0("SV_", as.character(df$AnnotSV_ID)) == as.character(sv_id), , drop = FALSE]
      }
      if (is.null(row) || nrow(row) == 0) {
        return()
      }

      states <- load_states()
      # state key stored as either AnnotSV_ID or SV_<AnnotSV_ID>
      key1 <- as.character(row$AnnotSV_ID[1])
      key2 <- paste0("SV_", key1)
      existing <- NULL
      if (!is.null(states[[key2]])) existing <- states[[key2]] else if (!is.null(states[[key1]])) existing <- states[[key1]]
      class_choice <- if (!is.null(existing$Class)) existing$Class else "Unselected"
      current(list(
        key = key2,
        id = key1,
        row = row,
        class_choice = class_choice,
        note_text = if (!is.null(existing$Note)) existing$Note else ""
      ))
      current_class_selection(class_choice)
      modalVisible(TRUE)
    }

    session$userData$show_sv_modal <- show_sv_modal

    output$modal <- renderReact({
      ns <- session$ns
      cur <- current()
      if (is.null(cur)) {
        return(NULL)
      }

      r <- cur$row

      # map display labels -> column names
      label_map <- list(
        "SV ID" = "AnnotSV_ID",
        "Type" = "Type",
        "Chromosome" = "Chr",
        "Start" = "Start",
        "End" = "End",
        "Length" = "SV_length",
        "Genes" = "Gene_name",
        "IMPACT QC" = "READ_SUPPORT_FILTERING"
      )

      mk_info_row <- function(display_label, colname) {
        val <- get_field_value(colname, r)
        value_node <- if (nzchar(val)) val else "(missing)"
        list(
          tags$div(class = "vm-label", paste0(display_label, ":")),
          tags$div(class = "vm-value", value_node)
        )
      }

      info_cells <- do.call(c, lapply(names(label_map), function(lbl) mk_info_row(lbl, label_map[[lbl]])))

      sf$Modal(
        isOpen = modalVisible(),
        isBlocking = FALSE,
        topOffsetFixed = TRUE,
        styles = list(main = list(minWidth = 720, maxWidth = "92vw")),
        sf$Stack(
          tokens = list(padding = "12px", childrenGap = "10px"),
          # Header
          div(
            style = list(display = "flex"),
            sf$Text(paste0("SV: ", cur$id), variant = "large"),
            div(style = list(flexGrow = 1)),
            sf$IconButton.shinyInput(ns("hide_modal"), iconProps = list(iconName = "Cancel"))
          ),
          # Info grid
          tagList(
            tags$style(HTML(".vm-grid{display:grid;grid-template-columns:max-content 1fr;column-gap:12px;row-gap:8px;align-items:start}.vm-label{font-weight:600;white-space:nowrap}.vm-value{overflow-wrap:anywhere}")),
            tags$div(class = "vm-grid", info_cells)
          ),
          # Classification dropdown
          sf$Dropdown.shinyInput(
            ns("class"),
            label = "User variant interpretation",
            options = list(
              list(key = "Unselected", text = "Unselected"),
              list(key = "High Impact", text = "High Impact"),
              list(key = "Potential Candidate", text = "Potential Candidate"),
              list(key = "Discard", text = "Discard")
            ),
            selectedKey = current_class_selection()
          ),
          sf$TextField.shinyInput(ns("note"), value = cur$note_text, multiline = TRUE, rows = 6),
          div(
            style = list(display = "flex", justifyContent = "flex-end"),
            sf$PrimaryButton.shinyInput(ns("save"), text = "Save"),
            sf$DefaultButton.shinyInput(ns("cancel"), text = "Cancel", style = list(marginLeft = "8px"))
          )
        )
      )
    })

    observeEvent(input$hide_modal, {
      modalVisible(FALSE)
    })
    observeEvent(input$cancel, {
      modalVisible(FALSE)
    })

    observeEvent(input$class, {
      if (!is.null(input$class)) {
        val <- if (is.list(input$class) && !is.null(input$class$selectedKey)) {
          input$class$selectedKey
        } else {
          input$class
        }
        current_class_selection(val)
      }
    }, ignoreInit = TRUE)

    observeEvent(input$save, {
      cur <- current()
      if (is.null(cur)) {
        return()
      }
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
        Class = ifelse(is.null(chosen) || identical(chosen, ""), "Unselected", chosen),
        Note = ifelse(is.null(input$note), "", input$note),
        saved_at = Sys.time()
      )

      ok <- save_states(states)
      states_reactive(load_states())
      modalVisible(FALSE)
    })

    observeEvent(sample_id(),
      {
        states_reactive(load_states())
      },
      ignoreInit = FALSE
    )

    list(
      show_sv_modal = show_sv_modal,
      states = states_reactive
    )
  })
}
