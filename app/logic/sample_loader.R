# ─────────────────────────────────────────────────────────────────────────────
# File: app/logic/sample_loader.R
# ─────────────────────────────────────────────────────────────────────────────
# ─────────────────────────────────────────────────────────────────────────────
# Imports
# ─────────────────────────────────────────────────────────────────────────────
box::use(
  SeqArray[seqClose],
  fs[dir_ls, file_exists, path, path_file],
  purrr[map],
  stringr[str_remove, str_replace],
)

box::use(
  app/logic/data_manager[load_cnv_data, load_gds_data, load_sv_data],
)

# ─────────────────────────────────────────────────────────────────────────────
# Logic functions
# ─────────────────────────────────────────────────────────────────────────────
# Get sample names from .gds files in directory
#' @export
get_sample_names <- function(dir) {
  files <- dir_ls(dir, regexp = "\\.gds$")
  names <- path_file(files)
  names <- str_remove(names, "\\.gds$")
  str_replace(names, "_SNV_IMPACT$", "")
}
# Construct expected file paths for a sample
#' @export
expected_sample_paths <- function(sample, dir) {
  files <- list(
    snv = path(dir, paste0(sample, "_SNV_IMPACT.gds")),
    sv  = path(dir, paste0(sample, "_SV_IMPACT.tsv")),
    cnv = path(dir, paste0(sample, "_CNV_IMPACT.txt")),
    gda = path(dir, "GeneList.txt")
  )
  map(files, function(fp) {
    if (file_exists(fp)) fp else NULL
  })
}
# Safely close any open GDS handle
#' @export
close_gds_handle <- function(gds_handle, gds_path) {
  file_handle <- gds_handle()
  if (!is.null(file_handle)) {
    try(seqClose(file_handle), silent = TRUE)
    gds_handle(NULL)
    gds_path(NULL)
  }
  invisible(NULL)
}
# Load sample data with graceful partial-failure tolerance
#' @export
load_sample_files <- function(sample, dir) {
  paths <- expected_sample_paths(sample, dir)

  result <- list(
    gds = NULL,
    sv = NULL,
    cnv = NULL,
    errors = character(),
    warnings = character()
  )

  # Try to load GDS
  if (!is.null(paths$snv)) {
    gds_result <- tryCatch(
      {
        load_gds_data(paths$snv)
      },
      error = function(e) {
        result$errors <<- c(result$errors, paste("GDS:", e$message))
        NULL
      }
    )
    if (!is.null(gds_result)) {
      result$gds <- gds_result
    }
  }

  # Try to load SV
  if (!is.null(paths$sv)) {
    sv_result <- tryCatch(
      {
        load_sv_data(paths$sv)
      },
      error = function(e) {
        result$errors <<- c(result$errors, paste("SV:", e$message))
        NULL
      }
    )
    if (!is.null(sv_result)) {
      result$sv <- sv_result
    }
  }

  # Try to load CNV
  if (!is.null(paths$cnv)) {
    cnv_result <- tryCatch(
      {
        load_cnv_data(paths$cnv, include_failed = FALSE)
      },
      error = function(e) {
        result$errors <<- c(result$errors, paste("CNV:", e$message))
        NULL
      }
    )
    if (!is.null(cnv_result)) {
      result$cnv <- cnv_result
    }
  }

  # Check if any data loaded
  any_loaded <- any(!sapply(list(result$gds, result$sv, result$cnv), is.null))
  result$any_data_loaded <- any_loaded
  result$partial_failure <- any_loaded && length(result$errors) > 0

  return(result)
}
