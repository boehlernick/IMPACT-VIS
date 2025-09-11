# File: app/logic/data_manager.R
box::use(
  SeqArray[seqClose, seqGetData, seqOpen, seqResetFilter, seqSetFilter],
  fs[file_exists],
  readr[read_delim, read_tsv],
)

#' Load GDS data for a sample
#' @export
load_gds_data <- function(gds_path, num_variants = 1000, filters = list(), bravo_thresh = NULL) {
  if (!file_exists(gds_path)) {
    return(NULL)
  }

  gds <- seqOpen(gds_path)
  on.exit(seqClose(gds), add = TRUE)

  # If filters are supplied, apply them to the open GDS handle so subsequent
  # seqGetData calls reflect the filtered set.
  if (!is.null(filters) && length(filters) > 0) {
    tryCatch(
      {
        apply_gds_filters(gds, filters = filters, bravo_thresh = bravo_thresh)
      },
      error = function(e) {
        # If filtering fails, reset filters and proceed
        try(seqResetFilter(gds), silent = TRUE)
      }
    )
  } else if (!is.null(bravo_thresh)) {
    # No other filters but a bravo threshold requested
    tryCatch(
      {
        apply_gds_filters(gds, filters = list(), bravo_thresh = bravo_thresh)
      },
      error = function(e) try(seqResetFilter(gds), silent = TRUE)
    )
  } else {
    try(seqResetFilter(gds), silent = TRUE)
  }

  # Full list of variant ids (possibly filtered)
  variant_ids_all <- seqGetData(gds, "variant.id")
  n_var_all <- length(variant_ids_all)
  if (n_var_all == 0) {
    return(data.frame())
  }

  # Now consider only the (possibly filtered) variants for ranking and plotting
  variant_ids <- seqGetData(gds, "variant.id")
  n_var <- length(variant_ids)
  if (n_var == 0) {
    return(data.frame())
  }

  # Limit number of variants
  num_variants <- min(num_variants, n_var)

  # Get impact_score for ranking
  impact_score_all <- tryCatch(
    seqGetData(
      gds, "annotation/info/impact_score"
    ),
    error = function(e) rep(NA_real_, n_var)
  )
  impact_score_all <- as.numeric(impact_score_all)
  order_idx <- order(impact_score_all, decreasing = TRUE, na.last = TRUE)
  top_idx <- order_idx[seq_len(num_variants)]
  top_ids <- variant_ids[top_idx]

  # Restrict to the top N variants for data extraction
  seqSetFilter(gds, variant.id = top_ids, verbose = FALSE)

  # Helper to safely extract annotation fields (returns vector length num_variants)
  safe_get <- function(node, default = NA) {
    out <- tryCatch(seqGetData(gds, node), error = function(e) NULL)
    if (is.null(out)) {
      return(rep(default, num_variants))
    }
    length(out) <- num_variants
    out
  }

  # Extract core fields
  chromosome <- safe_get("chromosome")
  position <- as.numeric(safe_get("position"))
  impact_score <- safe_get("annotation/info/impact_score")
  impact_score_calc <- safe_get("annotation/info/impact_score_calc")
  varinfo <- safe_get("annotation/info/FunctionalAnnotation/VarInfo")
  genes <- safe_get("annotation/info/FunctionalAnnotation/genecode_comprehensive_info")
  # Prefer preprocessed clnsig_index/lookup nodes (more efficient for filtered sets)
  clinvar <- tryCatch(
    {
      # After seqSetFilter to top_ids above, seqGetData will return only the filtered variants.
      lookup <- seqGetData(gds, "annotation/info/clnsig_lookup")
      clnsig_ids <- seqGetData(gds, "annotation/info/clnsig_index")
      clnsig_len <- seqGetData(gds, "annotation/info/clnsig_index_range")
      if (is.null(clnsig_ids) || length(clnsig_len) == 0 || is.null(lookup)) stop("no_index")
      # Reconstruct human-readable comma-separated clinvar string per variant
      ends <- cumsum(clnsig_len)
      starts <- if (length(ends) > 0) c(1, head(ends, -1)) else integer(0)
      n <- length(clnsig_len)
      out <- character(n)
      for (i in seq_len(n)) {
        if (is.na(clnsig_len[i]) || clnsig_len[i] <= 0) {
          out[i] <- "No data available"
        } else {
          ids <- clnsig_ids[starts[i]:ends[i]]
          # guard against NA ids
          ids <- ids[!is.na(ids) & ids > 0 & ids <= length(lookup)]
          if (length(ids) == 0) {
            out[i] <- "No data available"
          } else {
            out[i] <- paste(lookup[ids], collapse = ", ")
          }
        }
      }
      out
    },
    error = function(e) {
      # fallback to raw clinvar string node
      cv <- tryCatch(
        seqGetData(gds, "annotation/info/FunctionalAnnotation/clnsig"),
        error = function(e) rep("", num_variants)
      )
      cv[cv == ""] <- "No data available"
      cv
    }
  )
  # ClinVar disease annotations (may be empty/missing)
  clinvar_disease <- safe_get("annotation/info/FunctionalAnnotation/clndn")
  bravo_af <- safe_get("annotation/info/FunctionalAnnotation/bravo_af")
  aloft_prediction <- safe_get("annotation/info/FunctionalAnnotation/aloft_description")
  aloft_score <- safe_get("annotation/info/FunctionalAnnotation/aloft_value")

  tier <- tryCatch(seqGetData(gds, "annotation/info/tier"), error = function(e) rep(NA, num_variants))

  dosage <- tryCatch(seqGetData(gds, "$dosage"), error = function(e) NULL)
  dosage_alt <- tryCatch(seqGetData(gds, "$dosage_alt"), error = function(e) NULL)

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

  dosage_vec <- as.vector(dosage[1, ])
  dosage_alt_vec <- as.vector(dosage_alt[1, ])

  shape <- ifelse(!is.na(dosage_alt_vec) & dosage_alt_vec == 2, "diamond", "circle")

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
    REF = dosage_vec,
    ALT = dosage_alt_vec,
    Shape = shape,
    Bravo_AF = format(bravo_af, scientific = FALSE),
    ALoFT_Prediction = aloft_prediction,
    ALoFT_Score = aloft_score,
    stringsAsFactors = FALSE
  )

  return(df)
}

#' Load CNV data for a sample (optional)
#' @export
load_cnv_data <- function(cnv_path) {
  if (!file_exists(cnv_path)) {
    return(NULL)
  }
  read_delim(cnv_path, delim = "\t", show_col_types = FALSE)
}

#' Load SV data for a sample (optional)
#' @export
load_sv_data <- function(sv_path) {
  if (!file_exists(sv_path)) {
    return(NULL)
  }
  read_tsv(sv_path, show_col_types = FALSE)
}

#' Load gene list if present (optional)
#' @export
load_gene_list <- function(gene_list_path) {
  if (!file_exists(gene_list_path)) {
    return(NULL)
  }
  readLines(gene_list_path)
}

#' Filter variants based on active filters (stub)
#' @export
filter_variants <- function(variants, filters) {
  # Implement filtering logic based on filters list
  variants
}


#' Get available ClinVar significance terms from an open GDS handle
#' Returns a character vector of unique terms (or NULL on error)
#' @export
get_clnsig_terms <- function(gds_h) {
  if (is.null(gds_h)) {
    return(NULL)
  }
  close_after <- FALSE
  # If a path string is provided, open the GDS temporarily
  if (is.character(gds_h) && length(gds_h) == 1 && nzchar(gds_h)) {
    if (!file.exists(gds_h)) {
      return(NULL)
    }
    gds_h <- seqOpen(gds_h)
    close_after <- TRUE
  }
  on.exit(
    {
      if (close_after && !is.null(gds_h)) try(seqClose(gds_h), silent = TRUE)
    },
    add = TRUE
  )

  # Prefer preprocessed lookup
  lookup <- tryCatch(seqGetData(gds_h, "annotation/info/clnsig_lookup"), error = function(e) NULL)
  if (!is.null(lookup) && length(lookup) > 0) {
    return(as.character(lookup))
  }

  # Fallback: read raw clinvar strings and split
  clnsig_raw <- tryCatch(seqGetData(gds_h, "annotation/info/FunctionalAnnotation/clnsig"), error = function(e) NULL)
  if (is.null(clnsig_raw)) {
    return(NULL)
  }
  # Split by comma and trim
  terms <- unique(unlist(lapply(clnsig_raw, function(x) {
    if (is.na(x) || identical(x, "")) {
      return(character(0))
    }
    parts <- strsplit(x, ",")[[1]]
    trimws(parts)
  })))
  terms[terms != ""]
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
  if (is.null(gds_h)) {
    return(invisible(NULL))
  }
  vid_all <- tryCatch(seqGetData(gds_h, "variant.id"), error = function(e) integer(0))
  n_all <- length(vid_all)
  if (n_all == 0) {
    seqSetFilter(gds_h, variant.id = integer(0), verbose = FALSE)
    return(invisible(NULL))
  }

  keep_logical <- rep(TRUE, n_all)

  # ClinVar filtering
  if (!is.null(filters$clinvar) && length(filters$clinvar) > 0) {
    # First attempt: exact flag nodes under annotation/info/clnsig_flags/<flag>
    # Map canonical user-visible labels to expected flag node names
    label_to_flag <- c(
      "Pathogenic" = "pathogenic",
      "Likely pathogenic" = "likely_pathogenic",
      "Uncertain significance" = "uncertain_significance",
      "Likely benign" = "likely_benign",
      "Benign" = "benign",
      "Pathogenic, low penetrance" = "pathogenic_low_penetrance",
      "Likely pathogenic, low penetrance" = "likely_pathogenic_low_penetrance",
      "Established risk allele" = "established_risk_allele",
      "Likely risk allele" = "likely_risk_allele",
      "Uncertain risk allele" = "uncertain_risk_allele",
      "affects" = "affects",
      "association" = "association",
      "drug response" = "drug_response",
      "confers sensitivity" = "confers_sensitivity",
      "protective" = "protective",
      "other" = "other",
      "Conflicting Interpretations" = "conflicting_interpretations_of_pathogenicity",
      "not provided" = "not_provided"
    )

    # Respect legacy tokens but treat selected explicit labels separately
    selected_labels <- setdiff(filters$clinvar, c("exclude_benign", "pathogenic_only"))

    # Try to fetch flag nodes for any selected label; if present use them (exact match, non-overlapping)
    flag_vectors <- list()
    any_flags_found <- FALSE
    if (length(selected_labels) > 0) {
      for (lab in selected_labels) {
        mapped <- label_to_flag[lab]
        if (is.na(mapped) || !nzchar(mapped)) next
        node_path <- paste0("annotation/info/clnsig_flags/", mapped)
        vec <- tryCatch(seqGetData(gds_h, node_path), error = function(e) NULL)
        if (!is.null(vec) && length(vec) == n_all) {
          any_flags_found <- TRUE
          flag_vectors[[lab]] <- as.logical(vec)
        }
      }
    }

    if (any_flags_found) {
      # Combine selected flags using OR (include variants matching any selected flag)
      combined <- rep(FALSE, n_all)
      for (v in flag_vectors) combined <- combined | v
      keep_logical <- keep_logical & combined

      # Still honor legacy tokens if provided
      if ("exclude_benign" %in% filters$clinvar) {
        # try to fetch benign flag explicitly; if not present, fall back to string matching later
        node_benign <- tryCatch(seqGetData(gds_h, "annotation/info/clnsig_flags/benign"), error = function(e) NULL)
        if (!is.null(node_benign) && length(node_benign) == n_all) {
          keep_logical <- keep_logical & !as.logical(node_benign)
        } else {
          # fallback: string check
          clinvar_all <- tryCatch(seqGetData(gds_h, "annotation/info/FunctionalAnnotation/clnsig"), error = function(e) rep("", n_all))
          clinvar_all[is.na(clinvar_all)] <- ""
          keep_logical <- keep_logical & !grepl("\\bbenign\\b", clinvar_all, ignore.case = TRUE)
        }
      }

      if ("pathogenic_only" %in% filters$clinvar) {
        node_patho <- tryCatch(seqGetData(gds_h, "annotation/info/clnsig_flags/pathogenic"), error = function(e) NULL)
        if (!is.null(node_patho) && length(node_patho) == n_all) {
          conf_node <- tryCatch(seqGetData(gds_h, "annotation/info/clnsig_flags/conflicting"), error = function(e) NULL)
          if (!is.null(conf_node) && length(conf_node) == n_all) {
            keep_logical <- keep_logical & as.logical(node_patho) & !as.logical(conf_node)
          } else {
            keep_logical <- keep_logical & as.logical(node_patho)
          }
        } else {
          clinvar_all <- tryCatch(seqGetData(gds_h, "annotation/info/FunctionalAnnotation/clnsig"), error = function(e) rep("", n_all))
          clinvar_all[is.na(clinvar_all)] <- ""
          keep_logical <- keep_logical & grepl("Pathogenic", clinvar_all, ignore.case = TRUE) & !grepl("Conflicting", clinvar_all, ignore.case = TRUE)
        }
      }
    } else {
      # No flag nodes detected for selected labels: fall back to index/lookup or string checks
      lookup <- tryCatch(seqGetData(gds_h, "annotation/info/clnsig_lookup"), error = function(e) NULL)
      clnsig_ids_all <- tryCatch(seqGetData(gds_h, "annotation/info/clnsig_index"), error = function(e) NULL)
      clnsig_len_all <- tryCatch(seqGetData(gds_h, "annotation/info/clnsig_index_range"), error = function(e) NULL)
      if (!is.null(lookup) && !is.null(clnsig_ids_all) && !is.null(clnsig_len_all)) {
        # Reconstruct per-variant id lists without creating large character vectors
        nlen <- length(clnsig_len_all)
        ends <- cumsum(clnsig_len_all)
        starts <- if (nlen > 0) c(1, head(ends, -1)) else integer(0)
        split_ids_all <- vector("list", nlen)
        for (i in seq_len(nlen)) {
          if (is.na(clnsig_len_all[i]) || clnsig_len_all[i] <= 0) {
            split_ids_all[[i]] <- integer(0)
          } else {
            idxs <- clnsig_ids_all[starts[i]:ends[i]]
            split_ids_all[[i]] <- idxs[!is.na(idxs) & idxs > 0 & idxs <= length(lookup)]
          }
        }

        # Handle special tokens and arbitrary selected terms
        selected_terms <- setdiff(filters$clinvar, c("exclude_benign", "pathogenic_only"))

        # Exclude any variant that has ≥1 excluded term (legacy token)
        if ("exclude_benign" %in% filters$clinvar) {
          exclude_ids <- which(tolower(lookup) %in% tolower(c("Benign", "Likely_benign", "Benign/Likely_benign")))
          has_excl <- vapply(split_ids_all, function(x) any(x %in% exclude_ids), logical(1))
          keep_logical <- keep_logical & !has_excl
        }

        # Include only variants that have ≥1 included term (legacy pathogenic_only)
        if ("pathogenic_only" %in% filters$clinvar) {
          include_ids <- which(tolower(lookup) %in% tolower(c("Pathogenic", "Likely_pathogenic", "Pathogenic/Likely_pathogenic")))
          conflict_ids <- which(tolower(lookup) %in% tolower(c("Conflicting")))
          has_path <- vapply(split_ids_all, function(x) any(x %in% include_ids), logical(1))
          has_conf <- vapply(split_ids_all, function(x) any(x %in% conflict_ids), logical(1))
          keep_logical <- keep_logical & has_path & !has_conf
        }

        # If user selected explicit terms via chips, treat them as include-any
        if (length(selected_terms) > 0) {
          # Map selected terms to lookup ids (case-insensitive match)
          selected_ids <- which(tolower(lookup) %in% tolower(selected_terms))
          if (length(selected_ids) > 0) {
            has_sel <- vapply(split_ids_all, function(x) any(x %in% selected_ids), logical(1))
            keep_logical <- keep_logical & has_sel
          } else {
            # No matching lookup IDs — conservatively filter out all
            keep_logical <- rep(FALSE, length(keep_logical))
          }
        }
      } else {
        # Fallback: string-based checks (less efficient)
        clinvar_all <- tryCatch(seqGetData(gds_h, "annotation/info/FunctionalAnnotation/clnsig"), error = function(e) rep("", n_all))
        clinvar_all[is.na(clinvar_all)] <- ""
        selected_terms <- setdiff(filters$clinvar, c("exclude_benign", "pathogenic_only"))
        if ("exclude_benign" %in% filters$clinvar) {
          keep_logical <- keep_logical & !grepl("\\bbenign\\b", clinvar_all, ignore.case = TRUE)
        }
        if ("pathogenic_only" %in% filters$clinvar) {
          keep_logical <- keep_logical & grepl("Pathogenic", clinvar_all, ignore.case = TRUE) & !grepl("Conflicting", clinvar_all, ignore.case = TRUE)
        }
        if (length(selected_terms) > 0) {
          patt <- paste0(selected_terms, collapse = "|")
          keep_logical <- keep_logical & grepl(patt, clinvar_all, ignore.case = TRUE)
        }
      }
    }
  }
  
  # Tier filtering
  if (!is.null(filters$tier) && length(filters$tier) > 0) {
    tier_vec <- tryCatch(seqGetData(gds_h, "annotation/info/tier"), error = function(e) rep(NA, n_all))
    tier_vec <- as.character(tier_vec)
    keep_logical <- keep_logical & tier_vec %in% filters$tier
  }
  
  
  # Gene filtering
  if (!is.null(filters$genes) && length(filters$genes) > 0) {
    gene_vec <- tryCatch(seqGetData(gds_h, "annotation/info/FunctionalAnnotation/genecode_comprehensive_info"), error = function(e) rep("", n_all))
    keep_logical <- keep_logical & sapply(gene_vec, function(g) any(filters$genes %in% strsplit(g, ",")[[1]]))
  }
  
  
  
  

  # Alt-allele dosage genotype filters
  if (!is.null(filters$genotype)) {
    # Avoid loading full dosage matrices for all variants/samples. Instead
    # temporarily restrict to candidate variants (where keep_logical is TRUE)
    # so seqGetData returns a small matrix which we can slice for the sample.
    dosage_alt <- rep(NA_real_, n_all)
    cand_idx <- which(keep_logical)
    if (length(cand_idx) > 0) {
      # Temporarily restrict to candidates
      seqSetFilter(gds_h, variant.id = vid_all[cand_idx], verbose = FALSE)
      dosage_alt_sub <- tryCatch(seqGetData(gds_h, "$dosage_alt"), error = function(e) NULL)
      # Reset filter so we don't leave caller in a filtered state
      seqResetFilter(gds_h)
      if (!is.null(dosage_alt_sub) && is.matrix(dosage_alt_sub)) {
        # Use the first sample row (assumes single-sample GDS or sample of interest is first)
        r <- as.numeric(dosage_alt_sub[1, ])
        dosage_alt[cand_idx] <- r
      }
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


#' Apply filters by GDS path (open -> apply -> close)
#' @export
apply_gds_filters_path <- function(gds_path, filters = list(), bravo_thresh = NULL) {
  if (is.null(gds_path) || !nzchar(gds_path) || !file_exists(gds_path)) {
    return(invisible(NULL))
  }
  gds <- seqOpen(gds_path)
  on.exit(seqClose(gds), add = TRUE)
  apply_gds_filters(gds, filters = filters, bravo_thresh = bravo_thresh)
}
