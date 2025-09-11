# ─────────────────────────────────────────────────────────────────────────────
# File: app/logic/sample_loader.R
# ─────────────────────────────────────────────────────────────────────────────


# ─────────────────────────────────────────────────────────────────────────────
# Imports
# ─────────────────────────────────────────────────────────────────────────────
box::use(
  fs[dir_ls, path, path_file, file_exists],
  SeqArray[seqClose],
  stringr[str_remove, str_replace],
  purrr[map],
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
