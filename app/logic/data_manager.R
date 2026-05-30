box::use(
  SeqArray[seqClose, seqGetData, seqOpen, seqResetFilter, seqSetFilter],
  fs[file_exists],
  readr[read_delim, read_tsv],
)

box::use(
  app/logic/plot_gds[normalize_chromosome_values],
  app/logic/validators,
)

build_variant_key_from_components <- function(
    chromosome,
    position,
    ref_dosage,
    alt_dosage) {
  ref <- ifelse(is.na(ref_dosage), "", as.character(ref_dosage))
  alt <- ifelse(is.na(alt_dosage), "", as.character(alt_dosage))
  paste0(chromosome, "_", position, "_", ref, "_", alt)
}

extract_first_sample_dosage <- function(x, n_var) {
  if (is.matrix(x)) {
    return(x[1, ])
  }

  if (!is.null(x) && length(x) == n_var) {
    return(as.vector(x))
  }

  rep(NA_real_, n_var)
}

extract_current_gds_data <- function(gds, include_variant_key = FALSE) {
  variant_ids <- seqGetData(gds, "variant.id")
  n_var <- length(variant_ids)

  if (n_var == 0L) {
    return(data.frame())
  }

  safe_get <- function(node, default = NA) {
    val <- tryCatch(seqGetData(gds, node), error = function(e) NULL)
    if (is.null(val)) {
      rep(default, n_var)
    } else {
      val
    }
  }

  chromosome <- normalize_chromosome_values(safe_get("chromosome"))
  position <- as.numeric(safe_get("position"))
  impact_score <- safe_get("annotation/info/impact_score")
  impact_score_calc <- safe_get("annotation/info/impact_score_calc", default = "")
  varinfo <- safe_get("annotation/info/FunctionalAnnotation/VarInfo", default = "")
  genes <- safe_get(
    "annotation/info/FunctionalAnnotation/genecode_comprehensive_info",
    default = ""
  )

  clinvar <- tryCatch(
    {
      cv <- safe_get("annotation/info/FunctionalAnnotation/clnsig", default = "")
      cv[cv == ""] <- "No data available"
      cv
    },
    error = function(e) {
      cv <- safe_get("annotation/info/FunctionalAnnotation/clnsig", default = "")
      cv[cv == ""] <- "No data available"
      cv
    }
  )

  clinvar_disease <- safe_get(
    "annotation/info/FunctionalAnnotation/clndn",
    default = ""
  )
  bravo_af <- safe_get(
    "annotation/info/FunctionalAnnotation/bravo_af",
    default = NA_real_
  )
  aloft_prediction <- safe_get(
    "annotation/info/FunctionalAnnotation/aloft_description",
    default = ""
  )
  aloft_score <- safe_get(
    "annotation/info/FunctionalAnnotation/aloft_value",
    default = NA_real_
  )
  tier <- safe_get("annotation/info/tier", default = NA)

  dosage_mat <- tryCatch(seqGetData(gds, "$dosage"), error = function(e) NULL)
  dosage_alt_mat <- tryCatch(seqGetData(gds, "$dosage_alt"), error = function(e) NULL)

  dosage_vec <- extract_first_sample_dosage(dosage_mat, n_var)
  dosage_alt_vec <- extract_first_sample_dosage(dosage_alt_mat, n_var)

  shape <- ifelse(
    !is.na(dosage_alt_vec) & dosage_alt_vec >= 2,
    "diamond",
    "circle"
  )

  df <- data.frame(
    Chromosome = chromosome,
    Position = position,
    IMPACT_Score = impact_score,
    VarInfo = varinfo,
    Genes = genes,
    Tier = tier,
    IMPACT_Calc = impact_score_calc,
    ClinVar = clinvar,
    ClinVar_Disease = clinvar_disease,
    REF_dosage = dosage_vec,
    ALT_dosage = dosage_alt_vec,
    Shape = shape,
    Bravo_AF = format(bravo_af, scientific = FALSE, trim = TRUE),
    ALoFT_Prediction = aloft_prediction,
    ALoFT_Score = aloft_score,
    stringsAsFactors = FALSE
  )

  if (isTRUE(include_variant_key)) {
    df$VariantKey <- build_variant_key_from_components(
      df$Chromosome,
      df$Position,
      df$REF_dosage,
      df$ALT_dosage
    )
  }

  df
}

parse_requested_variant_keys <- function(variant_keys) {
  keys <- as.character(variant_keys)
  keys <- keys[!is.na(keys) & nzchar(keys) & !duplicated(keys)]

  if (!length(keys)) {
    return(data.frame(
      VariantKey = character(0),
      Chromosome = character(0),
      Position = numeric(0),
      stringsAsFactors = FALSE
    ))
  }

  parts <- strsplit(keys, "_", fixed = TRUE)
  out <- data.frame(
    VariantKey = keys,
    Chromosome = vapply(
      parts,
      function(x) if (length(x) >= 1) x[[1]] else NA_character_,
      character(1)
    ),
    Position = suppressWarnings(as.numeric(vapply(
      parts,
      function(x) if (length(x) >= 2) x[[2]] else NA_character_,
      character(1)
    ))),
    stringsAsFactors = FALSE
  )

  out[
    !is.na(out$Chromosome) & nzchar(out$Chromosome) & !is.na(out$Position),
    ,
    drop = FALSE
  ]
}

# ─────────────────────────────────────────────────────────────────────────────
# Data loading functions
# ─────────────────────────────────────────────────────────────────────────────

#' Load GDS Data with Filtering and Ranking
#'
#' Opens a GDS file, applies optional filters (ClinVar, Genotype, Tier),
#' ranks variants by IMPACT score, and retrieves the top N variants.
#' This function prioritizes on-disk processing via SeqArray filters to
#' minimize memory usage and prevent UI blocking.
#'
#' Includes validation before loading; returns NULL with warning if validation
#' fails.
#'
#' @param gds_path Character string. Path to the .gds file.
#' @param num_variants Integer. Maximum number of variants to return
#'   (default 1000).
#' @param filters Named list. Active filters (e.g.,
#'   \code{list(clinvar = "Pathogenic", genotype = "alt1")}).
#' @param bravo_thresh Numeric. Threshold for Bravo Allele Frequency
#'   (variants <= thresh are kept).
#' @return A data.frame containing variant annotations, or an empty data.frame
#'   if no variants match. Returns NULL with warning if file validation fails.
#' @export
load_gds_data <- function(gds_path,
                          num_variants = 1000,
                          filters = list(),
                          bravo_thresh = NULL) {
  if (!file_exists(gds_path)) {
    warning("GDS file not found: ", gds_path)
    return(NULL)
  }

  # Pre-load validation
  validation_result <- validators$validate_gds_file(gds_path)
  if (!validation_result$is_valid) {
    warning("GDS validation failed: ", validation_result$message)
    return(NULL)
  }

  gds <- seqOpen(gds_path, allow.duplicate = TRUE)
  # IMPORTANT: Ensure the file is closed on exit, even if errors occur.
  on.exit(seqClose(gds), add = TRUE)

  # 1. Apply Filters to the GDS handle
  if ((!is.null(filters) && length(filters) > 0) || !is.null(bravo_thresh)) {
    tryCatch(
      {
        apply_gds_filters(
          gds,
          filters = filters,
          bravo_thresh = bravo_thresh
        )
      },
      error = function(e) {
        warning("Filter application failed: ", e$message)
        seqResetFilter(gds)
      }
    )
  } else {
    seqResetFilter(gds)
  }

  # 2. Check resulting variant count
  variant_ids <- seqGetData(gds, "variant.id")
  n_var <- length(variant_ids)

  if (n_var == 0) {
    return(data.frame())
  }

  # 3. Ranking Strategy (Slicing the top N variants)
  num_variants <- min(num_variants, n_var)

  # Read score for ALL filtered variants
  impact_score_all <- tryCatch(
    seqGetData(gds, "annotation/info/impact_score"),
    error = function(e) rep(NA_real_, n_var)
  )

  # Sort and slice to get top N indices
  impact_score_all <- as.numeric(impact_score_all)
  order_idx <- order(impact_score_all, decreasing = TRUE, na.last = TRUE)
  top_idx <- order_idx[seq_len(num_variants)]
  top_ids <- variant_ids[top_idx]

  # 4. Final Subset: Set filter to exactly the Top N variants we want to visualize
  seqSetFilter(gds, variant.id = top_ids, verbose = FALSE)

  extract_current_gds_data(gds)
}

#' Load specific GDS variants by VariantKey
#'
#' Rehydrates exact SNV rows from a GDS file using VariantKey identifiers of
#' the form Chromosome_Position_REFdosage_ALTdosage.
#'
#' @param gds_path Character string. Path to the .gds file.
#' @param variant_keys Character vector of VariantKey values.
#' @return A data.frame containing the matched GDS annotations.
#' @export
load_gds_data_by_keys <- function(gds_path, variant_keys) {
  if (!file_exists(gds_path)) {
    warning("GDS file not found: ", gds_path)
    return(NULL)
  }

  validation_result <- validators$validate_gds_file(gds_path)
  if (!validation_result$is_valid) {
    warning("GDS validation failed: ", validation_result$message)
    return(NULL)
  }

  parsed_keys <- parse_requested_variant_keys(variant_keys)
  if (nrow(parsed_keys) == 0L) {
    return(data.frame())
  }

  gds <- seqOpen(gds_path, allow.duplicate = TRUE)
  on.exit(seqClose(gds), add = TRUE)

  seqResetFilter(gds, verbose = FALSE)

  variant_ids <- seqGetData(gds, "variant.id")
  if (length(variant_ids) == 0L) {
    return(data.frame())
  }

  chromosome <- normalize_chromosome_values(seqGetData(gds, "chromosome"))
  position <- as.numeric(seqGetData(gds, "position"))

  all_locations <- paste(chromosome, position, sep = ":")
  requested_locations <- unique(paste(parsed_keys$Chromosome, parsed_keys$Position, sep = ":"))
  candidate_idx <- which(all_locations %in% requested_locations)

  if (length(candidate_idx) == 0L) {
    return(data.frame())
  }

  seqSetFilter(gds, variant.id = variant_ids[candidate_idx], verbose = FALSE)
  df <- extract_current_gds_data(gds, include_variant_key = TRUE)

  if (!is.data.frame(df) || nrow(df) == 0L) {
    return(data.frame())
  }

  match_idx <- match(parsed_keys$VariantKey, df$VariantKey)
  match_idx <- match_idx[!is.na(match_idx)]

  if (!length(match_idx)) {
    return(data.frame())
  }

  out <- df[match_idx, , drop = FALSE]
  row.names(out) <- NULL
  out
}

#' Apply Filters to Open GDS Handle
#'
#' Modifies the GDS filter mask in-place based on provided criteria.
#'
#' @param gds_h Open SeqArray GDS file object.
#' @param filters Named list of filters
#'   (\code{$clinvar, $tier, $genes, $genotype}).
#' @param bravo_thresh Numeric upper limit for Bravo AF.
#' @return \code{NULL} (Invisibly)
#' @export
apply_gds_filters <- function(gds_h, filters = list(), bravo_thresh = NULL) {
  if (is.null(gds_h)) {
    return(invisible(NULL))
  }

  vid_all <- seqGetData(gds_h, "variant.id")
  n_all <- length(vid_all)
  if (n_all == 0) {
    return(invisible(NULL))
  }

  keep_logical <- rep(TRUE, n_all)

  # --- 1. ClinVar Filter ---
  if (!is.null(filters$clinvar) && length(filters$clinvar) > 0) {
    clnsig_vec <- tryCatch(
      seqGetData(gds_h, "annotation/info/FunctionalAnnotation/clnsig"),
      error = function(e) rep("", n_all)
    )
    clnsig_vec <- as.character(clnsig_vec)

    # Normalise terms to improve matching against UI selections, which may
    # contain commas/spaces while the GDS stores pipe/underscore-separated
    # values (e.g. "Pathogenic_low_penetrance").
    norm_terms <- function(x) {
      if (is.null(x)) {
        return(character(0))
      }
      x <- tolower(trimws(x))
      # replace non-alphanumerics with space, collapse runs, trim
      x <- gsub("[^a-z0-9]+", " ", x)
      x <- gsub(" +", " ", x)
      trimws(x)
    }
    filters_norm <- norm_terms(filters$clinvar)

    # clnsig may contain pipe/underscore/comma separated values (e.g.,
    # "Pathogenic|Likely_pathogenic" or "Pathogenic, low penetrance")
    # A variant matches if any of its ClinVar terms match any selected filter
    # term
    match_logical <- sapply(clnsig_vec, function(cv_str) {
      if (is.na(cv_str) || !nzchar(cv_str)) {
        return(FALSE)
      }
      # Split on common separators, normalise, then match
      cv_terms_raw <- strsplit(cv_str, "[|,;/\\s]+", perl = TRUE)[[1]]
      cv_terms <- norm_terms(cv_terms_raw)
      any(cv_terms %in% filters_norm)
    })
    keep_logical <- keep_logical & match_logical
  }

  # --- 2. Tier Filter ---
  if (!is.null(filters$tier) && length(filters$tier) > 0) {
    tier_vec <- tryCatch(
      seqGetData(gds_h, "annotation/info/tier"),
      error = function(e) rep(NA, n_all)
    )
    keep_logical <- keep_logical & (as.character(tier_vec) %in% filters$tier)
  }

  # --- 3. Gene Filter ---
  if (!is.null(filters$genes) && length(filters$genes) > 0) {
    gene_vec <- tryCatch(
      seqGetData(gds_h, "annotation/info/FunctionalAnnotation/genecode_comprehensive_info"),
      error = function(e) rep("", n_all)
    )
    patt <- paste0("(^|,)(", paste(filters$genes, collapse = "|"), ")($|,)")
    keep_logical <- keep_logical & grepl(patt, gene_vec)
  }

  # --- 4. Genotype Filter (Efficient subsetting) ---
  if (!is.null(filters$genotype)) {
    current_keep_idx <- which(keep_logical)
    if (length(current_keep_idx) > 0) {
      seqSetFilter(
        gds_h,
        variant.id = vid_all[current_keep_idx],
        verbose = FALSE
      )

      dosage_alt_sub <- tryCatch(
        seqGetData(gds_h, "$dosage_alt"),
        error = function(e) NULL
      )
      seqResetFilter(gds_h, verbose = FALSE)

      if (!is.null(dosage_alt_sub) && is.matrix(dosage_alt_sub)) {
        dos_vec <- dosage_alt_sub[1, ]
        subset_keep <- rep(FALSE, length(dos_vec))
        if (filters$genotype == "alt1") {
          subset_keep <- !is.na(dos_vec) & dos_vec == 1
        } else if (filters$genotype == "alt_ge2") {
          subset_keep <- !is.na(dos_vec) & dos_vec >= 2
        }

        keep_logical[current_keep_idx] <- keep_logical[current_keep_idx] &
          subset_keep
      }
    } else {
      keep_logical <- FALSE
    }
  }

  # --- 5. Bravo Filter ---
  if (!is.null(bravo_thresh)) {
    bravo_all <- tryCatch(
      seqGetData(gds_h, "annotation/info/FunctionalAnnotation/bravo_af"),
      error = function(e) rep(NA_real_, n_all)
    )
    bravo_all <- as.numeric(bravo_all)
    keep_logical <- keep_logical &
      (is.na(bravo_all) | bravo_all <= as.numeric(bravo_thresh))
  }

  # Apply Final Filter
  final_ids <- vid_all[keep_logical]
  seqSetFilter(gds_h, variant.id = final_ids, verbose = FALSE)
  invisible(NULL)
}

#' Load SV Data (AnnotSV TSV) with Validation
#'
#' Reads an AnnotSV-format TSV file with pre-load validation.
#' On validation failure, returns NULL with warning.
#'
#' @param sv_path Character string. Path to the SV TSV file.
#' @return A data.frame containing SV annotations, or NULL if validation fails.
#' @keywords internal
#' @export
load_sv_data <- function(sv_path) {
  if (!file_exists(sv_path)) {
    warning("SV file not found: ", sv_path)
    return(NULL)
  }

  # Pre-load validation
  validation_result <- validators$validate_sv_tsv(sv_path)
  if (!validation_result$is_valid) {
    warning("SV validation failed: ", validation_result$message)
    return(NULL)
  }

  # Load the TSV
  tryCatch(
    {
      read_tsv(sv_path, show_col_types = FALSE, na = c(".", ""))
    },
    error = function(e) {
      warning("Error loading SV file: ", e$message)
      NULL
    }
  )
}

#' Load CNV Data (IMPACT-CNV TXT) with Validation
#'
#' Reads an IMPACT-CNV format TXT file (no header, 6 tab-separated columns).
#' On validation failure, returns NULL with warning.
#'
#' Column order:
#' 1. cnv_identifier
#' 2. sample_id.chr.start.end.cnv_type
#' 3. interpretation (e.g., "Passed", "Failed")
#' 4. user_note
#' 5. date_and_time
#' 6. username
#'
#' @param cnv_path Character string. Path to the CNV TXT file.
#' @param include_failed Logical. Include CNVs with "Failed" interpretation
#'   (default: FALSE).
#' @return A data.frame containing CNV annotations, or NULL if validation
#'   fails.
#' @keywords internal
#' @export
load_cnv_data <- function(cnv_path, include_failed = FALSE) {
  if (!file_exists(cnv_path)) {
    warning("CNV file not found: ", cnv_path)
    return(NULL)
  }

  # Pre-load validation
  validation_result <- validators$validate_cnv_txt(cnv_path)
  if (!validation_result$is_valid) {
    warning("CNV validation failed: ", validation_result$message)
    return(NULL)
  }

  # Load the TXT (headerless, 7 columns)
  col_names <- c(
    "CNV_Identifier", "Sample_Interval", "Interpretation",
    "User_Note", "Additional_Note", "Date_Time", "Username"
  )

  tryCatch(
    {
      df <- read_delim(
        cnv_path,
        delim = "\t",
        col_names = col_names,
        col_types = readr::cols(),
        show_col_types = FALSE,
        na = c(".", "")
      )

      # Filter by interpretation if requested
      if (!include_failed) {
        df <- df[df$Interpretation == "Passed", , drop = FALSE]
      }

      df
    },
    error = function(e) {
      warning("Error loading CNV file: ", e$message)
      NULL
    }
  )
}
