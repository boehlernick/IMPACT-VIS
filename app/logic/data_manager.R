# ─────────────────────────────────────────────────────────────────────────────
# File: app/logic/data_manager.R
# Purpose: Data loading, preprocessing, and filtering for IMPACT app
# ─────────────────────────────────────────────────────────────────────────────

box::use(
  SeqArray[seqOpen, seqClose, seqGetData, seqSetFilter, seqSummary],
  fs[file_exists],
  dplyr[`%>%`, tibble],
  readr[read_tsv, read_delim],
  stringr[str_detect],
)

#' Load GDS data for a sample
#' @export
load_gds_data <- function(gds_path, num_variants = 1000) {
  if (!file.exists(gds_path)) {
    warning("GDS file not found: ", gds_path)
    return(NULL)
  }
  
  gds <- seqOpen(gds_path)
  on.exit(seqClose(gds), add = TRUE)
  
  
  # Get total number of variants
  variant_ids <- seqGetData(gds, "variant.id")
  n_var <- length(variant_ids)
  if (n_var == 0) {
    warning("No variants found in GDS: ", gds_path)
    return(NULL)
  }
  
  # Limit number of variants to avoid hanging
  num_variants <- min(num_variants, n_var)
  idx <- seq_len(num_variants)
  
  # Get impact_score to rank
  patho_score <- tryCatch(seqGetData(gds, "annotation/info/patho_score"),
                          error = function(e) rep(NA_real_, n_var))
  
  # Rank by impact_score (descending) and pick top N
  top_ids <- variant_ids[order(patho_score, decreasing = TRUE)[seq_len(num_variants)]]
  
  # Apply filter so all downstream seqGetData calls are restricted
  seqSetFilter(gds, variant.id = top_ids, verbose = FALSE)
  
  
  # Helper to safely extract annotation fields
  safe_get <- function(node, default = NA) {
    out <- tryCatch(seqGetData(gds, node), error = function(e) NULL)
    if (is.null(out)) return(rep(default, num_variants))
    # Defensive: pad/truncate to num_variants
  #  length(out) <- num_variants  # pad if too short
    return(out)
  }
  
  # Extract core fields
  chromosome         <- safe_get("chromosome")
  position           <- as.numeric(safe_get("position"))
  impact_score       <- safe_get("annotation/info/patho_score")
  varinfo            <- safe_get("annotation/info/FunctionalAnnotation/VarInfo")
  impact_score_calc  <- safe_get("annotation/info/patho_score_calc")
  genes              <- safe_get("annotation/info/FunctionalAnnotation/genecode_comprehensive_info")
  clinvar            <- safe_get("annotation/info/FunctionalAnnotation/clnsig")
  clinvar[clinvar == ""] <- "No data available"
  bravo_af           <- safe_get("annotation/info/FunctionalAnnotation/bravo_af")
  aloft_prediction   <- safe_get("annotation/info/FunctionalAnnotation/aloft_description")
  aloft_score        <- safe_get("annotation/info/FunctionalAnnotation/aloft_value")
  tier               <- safe_get("annotation/info/tier")
  
  # Dosage matrices (special handling for samples × variants)
  dosage      <- tryCatch(seqGetData(gds, "$dosage"), error = function(e) NULL)
  dosage_alt  <- tryCatch(seqGetData(gds, "$dosage_alt"), error = function(e) NULL)
  
  
  if (!is.null(dosage)) {
    dosage <- dosage[, idx, drop = FALSE]
  } else {
    dosage <- matrix(NA, nrow = 1, ncol = num_variants)
  }
  
  if (!is.null(dosage_alt)) {
    dosage_alt <- dosage_alt[, idx, drop = FALSE]
  } else {
    dosage_alt <- matrix(NA, nrow = 1, ncol = num_variants)
  }
  
  # Simplify to per-variant vectors (if multi-sample, take first sample for now)
  dosage_vec     <- as.vector(dosage[1, ])
  dosage_alt_vec <- as.vector(dosage_alt[1, ])
  
  # Shapes for plotting
  shape <- ifelse(dosage_alt_vec == 2, "diamond", "circle")
  
  # Assemble final data.frame
  df <- data.frame(
    Chromosome      = chromosome,
    Position        = position,
    IMPACT_Score    = impact_score,
    VarInfo         = varinfo,
    Genes           = genes,
    Tier            = tier,
    IMPACT_Calc     = impact_score_calc,
    ClinVar         = clinvar,
    REF             = dosage_vec,
    ALT             = dosage_alt_vec,
    Shape           = shape,
    Bravo_AF        = format(bravo_af, scientific = FALSE),
    ALoFT_Prediction= aloft_prediction,
    ALoFT_Score     = aloft_score,
    stringsAsFactors = FALSE
  )
  
  return(df)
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
