# ─────────────────────────────────────────────────────────────────────────────
# Imports
# ─────────────────────────────────────────────────────────────────────────────
box::use(
  fs[dir_ls, path_file],
  stringr[str_remove, str_replace],
)


# ─────────────────────────────────────────────────────────────────────────────
# Logic definition
# ─────────────────────────────────────────────────────────────────────────────

# Load and clean sample names from .gds files
#' @export
get_sample_names <- function(dir = "app/data/samples") {
  files <- dir_ls(dir, regexp = "\\.gds$")
  names <- path_file(files)
  names <- str_remove(names, "\\.gds$")
  names <- str_replace(names, "_SNV_IMPACT$", "")
  names
}
