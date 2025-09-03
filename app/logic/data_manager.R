# ─────────────────────────────────────────────────────────────────────────────
# File: app/logic/data_manager.R
# Purpose: Data loading, preprocessing, and filtering for IMPACT app
# ─────────────────────────────────────────────────────────────────────────────

box::use(
  fs[file_exists],
  readr[read_delim, read_tsv],
  SeqArray[seqClose, seqGetData, seqOpen, seqSetFilter, seqResetFilter],
)

#' Load GDS data for a sample
#' @export
load_gds_data <- function(gds_path, num_variants = 1000, filters = list(), bravo_thresh = NULL) {
  if (!file_exists(gds_path)) return(NULL)

  gds <- seqOpen(gds_path)
  on.exit(seqClose(gds), add = TRUE)

  # If filters are supplied, apply them to the open GDS handle so subsequent
  # seqGetData calls reflect the filtered set.
  if (!is.null(filters) && length(filters) > 0) {
    tryCatch({
      apply_gds_filters(gds, filters = filters, bravo_thresh = bravo_thresh)
    }, error = function(e) {
      # If filtering fails, reset filters and proceed
      try(seqResetFilter(gds), silent = TRUE)
    })
  } else if (!is.null(bravo_thresh)) {
    # No other filters but a bravo threshold requested
    tryCatch({
      apply_gds_filters(gds, filters = list(), bravo_thresh = bravo_thresh)
    }, error = function(e) try(seqResetFilter(gds), silent = TRUE))
  } else {
    try(seqResetFilter(gds), silent = TRUE)
  }

  # Full list of variant ids (possibly filtered)
  variant_ids_all <- seqGetData(gds, "variant.id")
  n_var_all <- length(variant_ids_all)
  if (n_var_all == 0) return(data.frame())

  # Now consider only the (possibly filtered) variants for ranking and plotting
  variant_ids <- seqGetData(gds, "variant.id")
  n_var <- length(variant_ids)
  if (n_var == 0) return(data.frame())

  # Limit number of variants
  num_variants <- min(num_variants, n_var)

  # Get impact_score for ranking
  impact_score_all <- tryCatch(seqGetData(gds, "annotation/info/impact_score"), error = function(e) rep(NA_real_, n_var))
  impact_score_all <- as.numeric(impact_score_all)
  order_idx <- order(impact_score_all, decreasing = TRUE, na.last = TRUE)
  top_idx <- order_idx[seq_len(num_variants)]
  top_ids <- variant_ids[top_idx]

  # Restrict to the top N variants for data extraction
  seqSetFilter(gds, variant.id = top_ids, verbose = FALSE)

  # Helper to safely extract annotation fields (returns vector length num_variants)
  safe_get <- function(node, default = NA) {
    out <- tryCatch(seqGetData(gds, node), error = function(e) NULL)
    if (is.null(out)) return(rep(default, num_variants))
    length(out) <- num_variants
    out
  }

  # Extract core fields
  chromosome         <- safe_get("chromosome")
  position           <- as.numeric(safe_get("position"))
  impact_score       <- safe_get("annotation/info/impact_score")
  impact_score_calc  <- safe_get("annotation/info/impact_score_calc")
  varinfo            <- safe_get("annotation/info/FunctionalAnnotation/VarInfo")
  genes              <- safe_get("annotation/info/FunctionalAnnotation/genecode_comprehensive_info")
  clinvar            <- safe_get("annotation/info/FunctionalAnnotation/clnsig")
  clinvar[clinvar == ""] <- "No data available"
  bravo_af           <- safe_get("annotation/info/FunctionalAnnotation/bravo_af")
  aloft_prediction   <- safe_get("annotation/info/FunctionalAnnotation/aloft_description")
  aloft_score        <- safe_get("annotation/info/FunctionalAnnotation/aloft_value")

  tier <- tryCatch(seqGetData(gds, "annotation/info/tier"), error = function(e) rep(NA, num_variants))

  dosage      <- tryCatch(seqGetData(gds, "$dosage"), error = function(e) NULL)
  dosage_alt  <- tryCatch(seqGetData(gds, "$dosage_alt"), error = function(e) NULL)

  if (!is.null(dosage) && ncol(dosage) >= num_variants) {
    dosage <- dosage[, seq_len(num_variants), drop = FALSE]
  } else {
    dosage <- matrix(NA, nrow = 1, ncol = num_variants)
  }

  if (!is.null(dosage_alt) && ncol(dosage_alt) >= num_variants) {
    dosage_alt <- dosage_alt[, seq_len(num_variants), drop = FALSE]
  } else {
    dosage_alt <- matrix(NA, nrow = 1, ncol = num_variants)
  }

  dosage_vec     <- as.vector(dosage[1, ])
  dosage_alt_vec <- as.vector(dosage_alt[1, ])

  shape <- ifelse(!is.na(dosage_alt_vec) & dosage_alt_vec == 2, "diamond", "circle")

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


#' Apply active filters directly to an open GDS handle
#'
#' This function computes which variant IDs in the provided open GDS handle
#' should be kept given a `filters` named list and optional `bravo_thresh`.
#' It applies the selection using `seqSetFilter` on the provided handle.
#' @param gds_h An open GDS handle (as returned by SeqArray::seqOpen)
#' @param filters Named list of active filters. Supported keys: $clinvar (character vector containing any of "exclude_benign", "pathogenic_only"), $genotype ("alt1" or "alt_ge2")
#' @param bravo_thresh Numeric maximum allowed Bravo AF; NULL to skip
#' @export
apply_gds_filters <- function(gds_h, filters = list(), bravo_thresh = NULL) {
  if (is.null(gds_h)) return(invisible(NULL))
  vid_all <- tryCatch(seqGetData(gds_h, "variant.id"), error = function(e) integer(0))
  n_all <- length(vid_all)
  if (n_all == 0) {
    seqSetFilter(gds_h, variant.id = integer(0), verbose = FALSE)
    return(invisible(NULL))
  }

  keep_logical <- rep(TRUE, n_all)

  # ClinVar filtering
  if (!is.null(filters$clinvar) && length(filters$clinvar) > 0) {
    clinvar_all <- tryCatch(seqGetData(gds_h, "annotation/info/FunctionalAnnotation/clnsig"), error = function(e) rep("", n_all))
    clinvar_all[is.na(clinvar_all)] <- ""
    if ("exclude_benign" %in% filters$clinvar) {
      keep_logical <- keep_logical & !grepl("\\bbenign\\b", clinvar_all, ignore.case = TRUE)
    }
    if ("pathogenic_only" %in% filters$clinvar) {
      keep_logical <- keep_logical & grepl("Pathogenic", clinvar_all, ignore.case = TRUE) & !grepl("Conflicting", clinvar_all, ignore.case = TRUE)
    }
  }

  # Alt-allele dosage genotype filters
  if (!is.null(filters$genotype)) {
    dosage_alt_raw <- tryCatch(seqGetData(gds_h, "$dosage_alt"), error = function(e) rep(NA_real_, n_all))
    if (is.null(dosage_alt_raw)) {
      dosage_alt <- rep(NA_real_, n_all)
    } else if (is.matrix(dosage_alt_raw) && ncol(dosage_alt_raw) == n_all) {
      dosage_alt <- as.numeric(dosage_alt_raw[1, ])
    } else {
      dosage_alt <- as.numeric(as.vector(dosage_alt_raw))
      length(dosage_alt) <- n_all
    }
    if (filters$genotype == "alt1") {
      keep_logical <- keep_logical & (!is.na(dosage_alt) & dosage_alt == 1)
    } else if (filters$genotype == "alt_ge2") {
      keep_logical <- keep_logical & (!is.na(dosage_alt) & dosage_alt >= 2)
    }
  }

  # Bravo AF threshold: keep NA or values <= threshold
  if (!is.null(bravo_thresh)) {
    bravo_all <- tryCatch(seqGetData(gds_h, "annotation/info/FunctionalAnnotation/bravo_af"), error = function(e) rep(NA_real_, n_all))
    bravo_all <- as.numeric(bravo_all)
    keep_logical <- keep_logical & (is.na(bravo_all) | bravo_all <= as.numeric(bravo_thresh))
  }

  keep_idx <- which(keep_logical)
  if (length(keep_idx) == 0) seqSetFilter(gds_h, variant.id = integer(0), verbose = FALSE) else seqSetFilter(gds_h, variant.id = vid_all[keep_idx], verbose = FALSE)
  invisible(NULL)
}
