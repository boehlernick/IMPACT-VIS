#' Default labels for the info grid in the modal.
#' @return character vector
#' @export
tooltip_labels <- {
  c(
    "VarInfo", "Genes", "Chromosome", "Position", "IMPACT Score",
    "IMPACT Calc", "ClinVar", "ClinVar Disease", "REF", "ALT", "Bravo AF",
    "ALoFT Prediction", "ALoFT Score"
  )
}

#' Retrieve a field value using tolerant label-to-column matching.
#' Tries ' ', '_', '.' and case-insensitive fallbacks.
#' @param label character, e.g., 'IMPACT Score'
#' @param row one-row data.frame
#' @return scalar character; "" when not found
#' @export
get_field_value <- function(lbl, row) {
  if (is.null(row) || ncol(row) == 0) {
    return("")
  }
  # candidate column names to try
  candidates <- c(lbl, gsub(" ", "_", lbl), gsub(" ", ".", lbl), gsub(" ", "", lbl))
  names_row <- names(row)
  found <- intersect(candidates, names_row)
  if (length(found) == 0L) {
    # case-insensitive fallback
    lower_names <- tolower(names_row)
    i <- match(tolower(lbl), lower_names)
    if (!is.na(i)) {
      return(as.character(row[[i]]))
    }
    return("")
  }
  val <- row[[found[1]]]
  if (is.factor(val)) val <- as.character(val)
  if (is.null(val) || length(val) == 0) {
    return("")
  }
  as.character(val)
}
