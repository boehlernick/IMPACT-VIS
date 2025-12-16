#' Error Handling and UI Feedback for IMPACT-VIS
#'
#' This module provides functions to handle validation/parsing errors gracefully
#' and display user-friendly error messages in the Shiny app.

#' Create Error Modal UI
#'
#' Generates a Shiny modal dialog to display an error message to the user.
#'
#' @param title Modal title
#' @param message Error message text
#' @param details Optional detailed error information (e.g., stack trace)
#'
#' @return Shiny modal dialog
#'
#' @examples
#' \dontrun{
#' # In a Shiny app with shiny.fluent
#' shinyjs::runjs(
#'   error_modal(
#'     "File Upload Failed",
#'     "The SNV file could not be parsed.",
#'     "Missing required column: VC_IMPACT"
#'   )
#' )
#' }
#'
#' @keywords internal
error_modal <- function(title, message, details = NULL) {
  # Create a simple error message structure
  # This can be integrated with shiny.fluent or standard Shiny modals
  list(
    title = title,
    message = message,
    details = details,
    type = "error",
    dismissible = TRUE
  )
}

#' Display Error to User
#'
#' Sends an error notification to the Shiny session. Integrates with reactive UI.
#'
#' @param session Shiny session object
#' @param title Error title
#' @param message Error message
#' @param details Optional detailed error information
#'
#' @keywords internal
show_error <- function(session, title, message, details = NULL) {
  tryCatch(
    {
      shiny::showNotification(
        ui = shiny::HTML(paste(
          "<strong>", title, "</strong><br/>",
          message,
          if (!is.null(details)) paste("<br/><small>", details, "</small>") else ""
        )),
        type = "error",
        duration = NULL,
        closeButton = TRUE,
        session = session
      )
    },
    error = function(e) {
      warning("Could not show error notification:", e$message)
    }
  )
}

#' Display Warning to User
#'
#' Sends a warning notification to the Shiny session.
#'
#' @param session Shiny session object
#' @param title Warning title
#' @param message Warning message
#'
#' @keywords internal
show_warning <- function(session, title, message) {
  tryCatch(
    {
      shiny::showNotification(
        ui = shiny::HTML(paste("<strong>", title, "</strong><br/>", message)),
        type = "warning",
        duration = 10,
        closeButton = TRUE,
        session = session
      )
    },
    error = function(e) {
      warning("Could not show warning notification:", e$message)
    }
  )
}

#' Display Success Message to User
#'
#' Sends a success notification to the Shiny session.
#'
#' @param session Shiny session object
#' @param title Success title
#' @param message Success message
#'
#' @keywords internal
show_success <- function(session, title, message) {
  tryCatch(
    {
      shiny::showNotification(
        ui = shiny::HTML(paste("<strong>", title, "</strong><br/>", message)),
        type = "message",
        duration = 5,
        closeButton = TRUE,
        session = session
      )
    },
    error = function(e) {
      warning("Could not show success notification:", e$message)
    }
  )
}

#' Handle File Load Error with Graceful Fallback
#'
#' Attempts to load a file with validation. On failure, logs error and returns
#' a graceful fallback structure indicating load failure.
#'
#' @param file_path Path to file
#' @param file_type Type of file: "gds", "sv", or "cnv"
#' @param validation_fn Validation function to call (e.g., validate_gds_file)
#' @param load_fn Loading function to call if validation passes
#' @param fallback_value Value to return on failure (default: NULL)
#'
#' @return Loaded data on success, or fallback_value on failure
#'
#' @keywords internal
load_with_fallback <- function(file_path, file_type, validation_fn, load_fn, fallback_value = NULL) {
  # Step 1: Validate
  validation_result <- validation_fn(file_path)

  if (!validation_result$is_valid) {
    warning(sprintf(
      "Validation failed for %s file %s: %s",
      file_type, file_path, validation_result$message
    ))
    return(list(
      success = FALSE,
      data = fallback_value,
      error = validation_result$message,
      file_type = file_type
    ))
  }

  # Step 2: Load
  load_result <- tryCatch(
    {
      data <- load_fn(file_path)
      list(
        success = TRUE,
        data = data,
        error = NULL,
        file_type = file_type
      )
    },
    error = function(e) {
      list(
        success = FALSE,
        data = fallback_value,
        error = paste("Load error:", e$message),
        file_type = file_type
      )
    }
  )

  load_result
}

#' Load Multiple Files with Partial Failure Tolerance
#'
#' Loads GDS, SV, and CNV files for a sample. Returns whatever successfully
#' loads, with warnings for failures. Allows app to function with partial data.
#'
#' @param gds_path Path to GDS file (or NULL to skip)
#' @param sv_path Path to SV TSV file (or NULL to skip)
#' @param cnv_path Path to CNV TXT file (or NULL to skip)
#' @param load_gds_fn Function to load GDS (default: load_gds_file)
#' @param load_sv_fn Function to load SV (default: load_sv_file)
#' @param load_cnv_fn Function to load CNV (default: load_cnv_file)
#'
#' @return List with:
#' - `gds`: GDS data or NULL on failure
#' - `sv`: SV data or NULL on failure
#' - `cnv`: CNV data or NULL on failure
#' - `errors`: Character vector of error messages
#' - `warnings`: Character vector of warning messages
#'
#' @keywords internal
load_all_files_with_fallback <- function(
    gds_path = NULL,
    sv_path = NULL,
    cnv_path = NULL,
    load_gds_fn = NULL,
    load_sv_fn = NULL,
    load_cnv_fn = NULL) {
  errors <- character()
  warnings <- character()
  result <- list(gds = NULL, sv = NULL, cnv = NULL)

  # Load GDS if provided
  if (!is.null(gds_path)) {
    gds_result <- load_with_fallback(
      gds_path, "GDS",
      validators::validate_gds_file,
      load_gds_fn %||% function(p) NULL
    )
    if (gds_result$success) {
      result$gds <- gds_result$data
    } else {
      errors <- c(errors, paste("GDS:", gds_result$error))
    }
  }

  # Load SV if provided
  if (!is.null(sv_path)) {
    sv_result <- load_with_fallback(
      sv_path, "SV",
      validators::validate_sv_tsv,
      load_sv_fn %||% function(p) NULL
    )
    if (sv_result$success) {
      result$sv <- sv_result$data
    } else {
      errors <- c(errors, paste("SV:", sv_result$error))
    }
  }

  # Load CNV if provided
  if (!is.null(cnv_path)) {
    cnv_result <- load_with_fallback(
      cnv_path, "CNV",
      validators::validate_cnv_txt,
      load_cnv_fn %||% function(p) NULL
    )
    if (cnv_result$success) {
      result$cnv <- cnv_result$data
    } else {
      errors <- c(errors, paste("CNV:", cnv_result$error))
    }
  }

  # Check if any data loaded
  any_loaded <- any(!sapply(result, is.null))
  if (!any_loaded && length(errors) > 0) {
    # Critical failure: no data loaded and errors exist
    errors_msg <- paste(errors, collapse = "; ")
  } else if (length(errors) > 0) {
    # Partial failure: some data loaded but some failed
    warnings <- errors
  }

  result$errors <- errors
  result$warnings <- warnings
  result$partial_load <- any_loaded && length(errors) > 0

  result
}

#' Build User-Friendly Error Summary
#'
#' Converts internal error/warning lists into human-readable text.
#'
#' @param errors Character vector of error messages
#' @param warnings Character vector of warning messages
#' @param show_details Logical: include detailed info or just summary
#'
#' @return Formatted error summary string
#'
#' @keywords internal
format_error_summary <- function(errors = NULL, warnings = NULL, show_details = TRUE) {
  lines <- character()

  if (length(errors) > 0) {
    lines <- c(lines, "Failed to load:")
    lines <- c(lines, paste("  -", errors))
  }

  if (length(warnings) > 0) {
    if (length(errors) > 0) lines <- c(lines, "")
    lines <- c(lines, "Warnings:")
    lines <- c(lines, paste("  -", warnings))
  }

  if (length(lines) == 0) {
    lines <- "No errors"
  }

  paste(lines, collapse = "\n")
}
