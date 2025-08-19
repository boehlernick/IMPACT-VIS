# ─────────────────────────────────────────────────────────────────────────────
# File: app/logic/data_manager.R
# Purpose: Data loading, preprocessing, and filtering for IMPACT app
# ─────────────────────────────────────────────────────────────────────────────

box::use(
  SeqArray[seqOpen, seqClose, seqGetData],
  fs[file_exists],
  dplyr,
  readr[read_tsv, read_delim],
  stringr[str_detect],
)

#' Load GDS data for a sample
#' @export
load_gds_data <- function(gds_path) {
  if (!file_exists(gds_path)) return(NULL)
  gds <- seqOpen(gds_path)
  # Extract relevant fields (customize as needed)
  chromosome <- seqGetData(gds, "chromosome")
  position <- as.numeric(seqGetData(gds, "position"))
  impact_score <- seqGetData(gds, "annotation/info/patho_score")
  varinfo <- seqGetData(gds, "annotation/info/FunctionalAnnotation/VarInfo")
  impact_score_calc <- seqGetData(gds, "annotation/info/patho_score_calc")
  genes <- seqGetData(gds, "annotation/info/FunctionalAnnotation/genecode_comprehensive_info")
  clinvar <- seqGetData(gds, "annotation/info/FunctionalAnnotation/clnsig")
   clinvar[clinvar == ""] <- "No data available"
  bravo_af <- seqGetData(gds, "annotation/info/FunctionalAnnotation/bravo_af")
  aloft_prediction <- seqGetData(gds, "annotation/info/FunctionalAnnotation/aloft_description")
  aloft_score <- seqGetData(gds, "annotation/info/FunctionalAnnotation/aloft_value")
  tier <- seqGetData(gds, "annotation/info/tier")
  dosage <- seqGetData(gds, "$dosage")[,]
  dosage_alt <- seqGetData(gds, "$dosage_alt")[,]
  shape <- ifelse(dosage_alt == 2, "diamond", "circle")
  seqClose(gds)
  data.frame(
    Chromosome = chromosome,
    Position = position,
    IMPACT_Score = impact_score,
    VarInfo = varinfo,
    Genes = genes,
    Tier = tier,
    IMPACT_Calc = impact_score_calc,
    ClinVar = clinvar,
    REF = dosage,
    ALT = dosage_alt,
    shape = shape,
    Bravo_AF = format(bravo_af, scientific = FALSE),
    ALoFT_Prediction = aloft_prediction,
    ALoFT_Score = aloft_score
  )
}

#' Load CNV data for a sample (optional)
#' @export
load_cnv_data <- function(cnv_path) {
  if (!file_exists(cnv_path)) return(NULL)
  read_delim(cnv_path, delim = "\t", show_col_types = FALSE)
}

#' Load SV data for a sample (optional)
#' @export
load_sv_data <- function(sv_path) {
  if (!file_exists(sv_path)) return(NULL)
  read_tsv(sv_path, show_col_types = FALSE)
}

#' Load gene list if present (optional)
#' @export
load_gene_list <- function(gene_list_path) {
  if (!file_exists(gene_list_path)) return(NULL)
  readLines(gene_list_path)
}

#' Filter variants based on active filters (stub)
#' @export
filter_variants <- function(variants, filters) {
  # Implement filtering logic based on filters list
  variants
}
