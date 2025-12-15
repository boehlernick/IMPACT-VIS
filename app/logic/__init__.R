# Logic: application code independent from Shiny.
# https://go.appsilon.com/rhino-project-structure

#' @export
#' @keywords internal
box::use(
  app/logic/validators[validate_cnv_txt, validate_gds_file, validate_sv_tsv],
)