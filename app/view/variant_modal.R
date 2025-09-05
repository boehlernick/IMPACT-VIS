box::use(
  shiny[div, NS, tagList, observeEvent, reactiveVal, reactive, moduleServer],
  shiny.react[renderReact, reactOutput],
  shiny.fluent
)

#' Variant modal UI/server module
#' Provides a modal dialog to view and classify a variant and persist per-sample annotations
ui <- function(id) {
  ns <- NS(id)
  tagList(
    # reactOutput will render the shiny.fluent Modal when needed
    reactOutput(ns("modal"))
  )
}

server <- function(id, sample_id, get_variant_info, data_dir = reactive(NULL)) {
  moduleServer(id, function(input, output, session) {
    # reactive storage for current variant key/info
    current <- reactiveVal(NULL)

    # Load or create per-sample rds path (store in data source folder if provided)
    rds_path <- reactive({
      sid <- sample_id()
      if (is.null(sid) || !nzchar(sid)) return(NULL)
      dir <- NULL
      # prefer provided data_dir reactive (directory where data lives)
      if (!is.null(data_dir) && !is.null(data_dir())) dir <- data_dir()
      if (is.null(dir) || !nzchar(dir)) dir <- file.path(getwd(), "app", "data")
      # ensure directory exists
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

    # Show modal for a given variant
    show_variant_modal <- function(variant_key) {
      info <- get_variant_info()
      if (is.null(info) || nrow(info) == 0) return()
      row <- info[info$VariantKey == variant_key, , drop = FALSE]
      if (nrow(row) == 0) return()

      # current stored states for this sample
      states <- load_states()
      existing <- NULL
      if (!is.null(states[[variant_key]])) existing <- states[[variant_key]]

      class_choice <- if (!is.null(existing$Class)) existing$Class else "Unselected"
      note_text <- if (!is.null(existing$Note)) existing$Note else ""

  # set current and open the fluent modal
  current(list(key = variant_key, row = row))
  modalVisible(TRUE)
    }

    # reactive that controls visibility of the Modal
    modalVisible <- reactiveVal(FALSE)

    # expose a function to other modules to request modal show
    session$userData$show_variant_modal <- show_variant_modal

    # render shiny.fluent Modal into reactOutput
    output$modal <- renderReact({
      ns <- session$ns
      sf <- shiny.fluent
      sf$Modal(isOpen = modalVisible(),
        isBlocking = FALSE,
        sf$Stack(tokens = list(padding = "12px", childrenGap = "10px"),
          div(style = list(display = "flex"),
            sf$Text(paste0("Variant: ", if (!is.null(current()) && !is.null(current()$key)) current()$key else ""), variant = "large"),
            div(style = list(flexGrow = 1)),
            sf$IconButton.shinyInput(ns("hide_modal"), iconProps = list(iconName = "Cancel"))
          ),
          # classification dropdown (shiny.fluent input)
          sf$Dropdown.shinyInput(ns("class"),
            options = list(
              list(key = "Unselected", text = "Unselected"),
              list(key = "High Impact", text = "High Impact"),
              list(key = "Potential Candidate", text = "Potential Candidate"),
              list(key = "Discard", text = "Discard"),
              list(key = "Reviewed", text = "Reviewed")
            ),
            selectedKey = if (!is.null(current()) && !is.null(current()$key) && !is.null(load_states()[[current()$key]]$Class)) load_states()[[current()$key]]$Class else class_choice
          ),
          # note field
          sf$TextField.shinyInput(ns("note"), value = note_text, multiline = TRUE, rows = 6),
          div(style = list(display = "flex", justifyContent = "flex-end"),
            sf$PrimaryButton.shinyInput(ns("save"), text = "Save"),
            sf$DefaultButton.shinyInput(ns("cancel"), text = "Cancel", style = list(marginLeft = "8px"))
          )
        )
      )
    })

    # handle modal hide/cancel
    observeEvent(input$hide_modal, { modalVisible(FALSE) })
    observeEvent(input$cancel, { modalVisible(FALSE) })

    observeEvent(input$save, {
      cur <- current()
      if (is.null(cur)) return()
      key <- cur$key
      states <- load_states()
      # dropdown returns selectedKey; ensure we read correctly
      chosen <- NULL
      if (!is.null(input$class)) {
        # if Dropdown returns list with selectedKey
        if (is.list(input$class) && !is.null(input$class$selectedKey)) chosen <- input$class$selectedKey else chosen <- input$class
      }
      states[[key]] <- list(
        VariantKey = key,
        Class = ifelse(is.null(chosen) || identical(chosen, ""), "Unselected", chosen),
        Note = ifelse(is.null(input$note), "", input$note),
        saved_at = Sys.time()
      )
      ok <- save_states(states)
      # refresh reactive states and close
      states_reactive(load_states())
      modalVisible(FALSE)
    })

    # return reactive exposing loaded states (for initial drawing)
    states_reactive <- reactiveVal(list())
    # load whenever the sample changes (and once at startup)
    observeEvent(sample_id(), {
      states_reactive(load_states())
    }, ignoreInit = FALSE)
    

    list(
      show_variant_modal = show_variant_modal,
      states = states_reactive
    )
  })
}
