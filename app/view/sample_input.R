# ─────────────────────────────────────────────────────────────────────────────
# File: app/view/sidebar/sample_input.R
# ─────────────────────────────────────────────────────────────────────────────
# ─────────────────────────────────────────────────────────────────────────────
# Imports
# ─────────────────────────────────────────────────────────────────────────────
box::use(
  config[get],
  shiny[NS, moduleServer, observe, observeEvent, reactive, reactiveVal, req, showNotification],
  sf = shiny.fluent,
)

box::use(
  app/logic/sample_loader[
    close_gds_handle,
    expected_sample_paths,
    get_sample_names
  ],
)

# ─────────────────────────────────────────────────────────────────────────────
# UI
# ─────────────────────────────────────────────────────────────────────────────

#' Sample Manager UI: Dropdown for selecting current sample
#' @export
ui <- function(id) {
  ns <- NS(id)
  # Prefill dropdown options synchronously to avoid empty dropdown at init
  samples_init <- character(0)
  default_sample <- NULL
  try(
    {
      samples_init <- get_sample_names(get("default_sample_dir"))
      default_sample <- get("default_sample_id")
    },
    silent = TRUE
  )
  if (!is.null(default_sample) && !default_sample %in% samples_init) {
    default_sample <- NULL
  }
  opts <- if (length(samples_init) == 0) list() else lapply(samples_init, function(name) list(key = name, text = name))

  sf$Stack(
    tokens = list(childrenGap = 10),
    children = list(
      sf$Dropdown.shinyInput(
        inputId = ns("sample_dropdown"),
        label = "Current Sample",
        options = opts,
        placeholder = "Select a sample",
        multiSelect = FALSE,
        styles = list(root = list(width = "100%")),
        selectedKey = default_sample
      )
    )
  )
}

# ─────────────────────────────────────────────────────────────────────────────
# Server
# ─────────────────────────────────────────────────────────────────────────────

#' Sample Manager server: manages sample selection and GDS file state
#' @export
server <- function(id, default_dir = "app/data") {
  moduleServer(id, function(input, output, session) {
    message(paste0("Sample directory is: ", get("default_sample_dir")))

    # Reactive state for sample directory and GDS file
    sample_dir <- reactiveVal(get("default_sample_dir"))
    default_sample <- tryCatch(get("default_sample_id"), error = function(e) NULL)
    gds_handle <- reactiveVal(NULL)
    gds_path <- reactiveVal(NULL)

    # Reactive: list of available sample names in directory
    sample_names <- reactive({
      req(sample_dir())
      get_sample_names(sample_dir())
    })

    # Reactive: file paths for selected sample
    sample_file_paths <- reactive({
      req(selected_sample())
      expected_sample_paths(selected_sample(), sample_dir())
    })

    # Reactive status for CNV file presence/absence/malformed (present/missing/unknown)
    cnv_status <- reactiveVal("unknown")

    # Keep cnv_status in sync whenever available paths change
    observe({
      paths <- sample_file_paths()
      if (is.null(paths) || is.null(paths$cnv)) {
        cnv_status("missing")
      } else if (fs::file_exists(paths$cnv)) {
        cnv_status("present")
      } else {
        cnv_status("missing")
      }
    })

    # Reactive: currently selected sample from dropdown
    # Returns default_sample on initial load if input not yet initialized
    selected_sample <- reactive({
      # If input is not yet set and default sample is configured, return default
      if (is.null(input$sample_dropdown) && !is.null(default_sample)) {
        samples <- sample_names()
        if (default_sample %in% samples) {
          return(default_sample)
        }
      }
      req(input$sample_dropdown)
      input$sample_dropdown
    })

    # Update dropdown options when sample list changes
    observe({
      samples <- sample_names()
      if (length(samples) == 0) {
        showNotification(
          paste0(
            "No .gds files found in directory: '", sample_dir(), "'. ",
            "Please check the folder path or file naming convention."
          ),
          type = "warning",
          duration = NULL
        )
      }
      # Populate Dropdown with sample names and prefer the configured default when present.
      opts <- lapply(samples, function(name) list(key = name, text = name))

      selected_key <- NULL
      if (!is.null(input$sample_dropdown) && input$sample_dropdown %in% samples) {
        selected_key <- input$sample_dropdown
      } else if (!is.null(default_sample) && default_sample %in% samples) {
        selected_key <- default_sample
      }

      sf$updateDropdown.shinyInput(
        inputId = "sample_dropdown",
        options = opts,
        placeholder = "Select a sample",
        selectedKey = selected_key
      )
    })

    # Open GDS file when sample changes, close previous if needed
    observeEvent(selected_sample(),
      {
        paths <- sample_file_paths()
        gds_fp <- paths$snv
        if (is.null(gds_fp)) {
          close_gds_handle(gds_handle, gds_path)
          return()
        }
        full_path <- normalizePath(gds_fp, mustWork = FALSE)
        if (!file.exists(full_path)) {
          close_gds_handle(gds_handle, gds_path)
          return()
        }
        if (!is.null(gds_path()) && identical(gds_path(), full_path)) {
          return() # already open
        }
        close_gds_handle(gds_handle, gds_path)
        gds_path(full_path)
      },
      ignoreNULL = TRUE
    )

    # Return module API for other modules
    list(
      sample_file_paths = sample_file_paths, # File paths for selected sample
      gds_handle = reactive(gds_handle()), # Current GDS file handle
      gds_path = reactive(gds_path()), # Current GDS file path
      cnv_status = reactive(cnv_status()), # "present" | "missing" | "unknown"
      sample_id = selected_sample, # Selected sample id
      # Setter so other modules can report parsing/format errors
      set_cnv_status = function(val) {
        if (is.null(val)) val <- "unknown"
        if (!val %in% c("present", "missing", "malformed", "unknown")) val <- as.character(val)
        cnv_status(as.character(val))
      },
      close = function() close_gds_handle(gds_handle, gds_path) # Close handle utility
    )
  })
}
