# File: app/view/sidebar/export_ui.R
box::use(
  shiny[div, downloadButton, downloadHandler, moduleServer, NS, observeEvent, outputOptions, reactive, tagList],
  sf = shiny.fluent,
  shinyjs[click, useShinyjs],
  utils[write.csv],
)

# UI
ui <- function(id) {
  ns <- NS(id)
  tagList(
    useShinyjs(),
    sf$DefaultButton.shinyInput(
      inputId = ns("download_annotations_btn"),
      text = "Download Annotations",
      iconProps = list(iconName = "Download")
    ),
    # Keep it bindable while hidden
    div(
      style = "visibility: hidden;",
      downloadButton(ns("download_annotations"), label = "")
    )
  )
}

# SERVER — now accepts selected_sample_id reactive; directory fixed to app/data
server <- function(id, selected_sample_id = NULL) {
  moduleServer(id, function(input, output, session) {
    observeEvent(input$download_annotations_btn, {
      click(session$ns("download_annotations"))
    })

    # Helper: get current selection (supports reactive or plain string)
    selected <- reactive({
      if (is.null(selected_sample_id)) {
        return(NULL)
      }
      if (is.function(selected_sample_id)) selected_sample_id() else selected_sample_id
    })

    # Files are like: 1234567_SNV_IMPACT.gds_variant_states.rds
    list_sample_files <- function(dir, sample_id) {
      files <- list.files(dir, pattern = "_variant_states\\.rds$", full.names = TRUE)
      if (length(files) == 0) {
        return(character(0))
      }
      if (is.null(sample_id) || identical(sample_id, "") || length(sample_id) == 0) {
        return(files)
      }

      # Support single or multiple selected ids
      sis <- unique(as.character(sample_id))
      keep <- logical(length(files))

      # Match when filename STARTS with the sample id followed by '_' or '.' (your naming)
      # e.g., 1234567_SNV_IMPACT.gds_variant_states.rds
      for (si in sis) {
        keep <- keep | grepl(
          sprintf("^%s[_.]", gsub("([.^$|()*+?{}\\[\\]\\\\])", "\\\\\\1", si)),
          basename(files)
        )
      }
      files[keep]
    }

    collect_states <- function(dir, sample_id = NULL) {
      if (!dir.exists(dir)) {
        return(data.frame())
      }
      files <- list_sample_files(dir, sample_id)
      if (length(files) == 0) {
        return(data.frame())
      }

      rows <- list()
      for (f in files) {
        # Strip optional ".gds" before suffix, and take full prefix as sample_id_raw
        sample_id_raw <- sub("(?:\\.gds)?_variant_states\\.rds$", "", basename(f), perl = TRUE)

        states <- tryCatch(readRDS(f), error = function(e) list())
        if (length(states) == 0) next

        nm <- names(states)
        if (is.null(nm)) nm <- seq_along(states)
        for (i in seq_along(states)) {
          key <- as.character(nm[i])
          entry <- states[[i]]
          variant_key <- if (!is.null(entry$VariantKey)) as.character(entry$VariantKey) else key
          cls <- if (!is.null(entry$Class)) as.character(entry$Class) else "Unselected"
          note <- if (!is.null(entry$Note)) as.character(entry$Note) else ""
          saved_at <- if (!is.null(entry$saved_at)) as.character(entry$saved_at) else NA_character_
          vtype <- if (startsWith(key, "SV_")) "SV" else if (startsWith(key, "CNV_")) "CNV" else "SNV/Other"

          rows[[length(rows) + 1]] <- data.frame(
            sample_id = sample_id_raw, # you can post-process to just the numeric prefix if desired
            state_key = key,
            variant_key = variant_key,
            variant_type = vtype,
            class = cls,
            note = note,
            saved_at = saved_at,
            stringsAsFactors = FALSE
          )
        }
      }
      if (length(rows) == 0) {
        return(data.frame())
      }
      do.call(rbind, rows)
    }

    output$download_annotations <- downloadHandler(
      filename = function() {
        sel <- selected()
        sel_part <- if (!is.null(sel) && length(sel) > 0 && nzchar(sel[1])) {
          # If multiple, join the first few for readability
          paste0(paste(utils::head(sel, 3), collapse = "-"), if (length(sel) > 3) "-etc" else "")
        } else {
          "all"
        }
        paste0("variant_annotations_", sel_part, "_", Sys.Date(), ".csv")
      },
      contentType = "text/csv",
      content = function(file) {
        df <- collect_states("app/data", selected())
        # Always write a CSV so the user sees a download (even if empty)
        write.csv(df, file, row.names = FALSE)
      }
    )

    # Ensure binding even when hidden
    outputOptions(output, "download_annotations", suspendWhenHidden = FALSE)
  })
}
