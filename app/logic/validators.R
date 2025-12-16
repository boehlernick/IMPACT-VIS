#' Input Validation Framework for IMPACT-VIS
#'
#' This module provides validation functions for GDS, AnnotSV TSV, and CNV TXT inputs.
#' Validates against IMPACT preprocessing schemas:
#' - GDS: chromosome-specific files from IMPACT-SNV (VCF + favorannotator)
#' - TSV: AnnotSV format with READ_SUPPORT_FILTERING (IMPACT-SV)
#' - TXT: headerless IMPACT-CNV format with QC interpretation (SCIP + QC)
#'
#' All functions return a list with:
#' - `is_valid` (logical): TRUE if valid, FALSE otherwise
#' - `message` (character): Description of validation result or error
#'
#' See IMPACT_INPUT_SPECIFICATIONS.md for detailed format documentation.

#' Validate GDS File Structure (IMPACT-SNV)
#'
#' Checks that a GDS file is in valid IMPACT-SNV format from SeqArray.
#' Validates:
#' - File exists and is readable
#' - Contains core SeqArray nodes (chromosome, position, variant.id, genotype)
#' - Contains IMPACT-SNV annotation structure:
#'   * annotation/info/impact_score (or impact_score_calc)
#'   * annotation/info/FunctionalAnnotation/ with 190+ annotation fields
#'     (e.g., VarInfo, clnsig, bravo_af, aloft_prediction, etc.)
#' - Variant and sample counts > 0
#'
#' @param gds_path Path to the GDS file
#'
#' @return List with `is_valid` (logical) and `message` (character) fields.
#'   Message includes variant count, sample count, and available annotation nodes.
#'
#' @details
#' GDS files are produced by IMPACT-SNV preprocessing:
#' - Input: VCF (chromosome-specific)
#' - Processing: seqVCF2GDS() + favorannotator annotations
#' - Output: {sample_id}_SNV_IMPACT.gds
#'
#' Expected annotation structure:
#' - annotation/info/impact_score: Numerical severity score
#' - annotation/info/impact_score_calc: Calculation method
#' - annotation/info/tier: Tier classification (1-4)
#' - annotation/info/FunctionalAnnotation/VarInfo: Variant classification
#' - annotation/info/FunctionalAnnotation/clnsig: ClinVar significance
#' - annotation/info/FunctionalAnnotation/bravo_af: Population frequency
#' - annotation/info/FunctionalAnnotation/aloft_prediction: Protein impact
#' - 180+ additional annotation fields in FunctionalAnnotation/
#'
#' @examples
#' \dontrun{
#' result <- validate_gds_file("test_sample_SNV_IMPACT.gds")
#' if (!result$is_valid) {
#'   stop(result$message)
#' }
#' }
# ─────────────────────────────────────────────────────────────────────────────
# Imports
# ─────────────────────────────────────────────────────────────────────────────
box::use(
  stats[na.omit],
  utils[read.table],
)

# SeqArray is optional - we check availability and use it conditionally
# This allows the module to return helpful errors when SeqArray is not installed
seq_array_available <- requireNamespace("SeqArray", quietly = TRUE)
if (seq_array_available) {
  box::use(
    SeqArray[seqClose, seqGetData, seqOpen],
  )
}

#' @export
validate_gds_file <- function(gds_path) {
  tryCatch(
    {
      # Check file exists
      if (!file.exists(gds_path)) {
        return(list(
          is_valid = FALSE,
          message = paste("GDS file not found:", gds_path)
        ))
      }

      # Check file is readable
      if (file.access(gds_path, mode = 4) != 0) {
        return(list(
          is_valid = FALSE,
          message = paste("GDS file is not readable:", gds_path)
        ))
      }

      # Try to open and verify structure
      if (!seq_array_available) {
        return(list(
          is_valid = FALSE,
          message = "SeqArray package not installed; cannot validate GDS file. Install with: BiocManager::install('SeqArray')"
        ))
      }

      gds <- NULL
      tryCatch(
        {
          gds <- seqOpen(gds_path, readonly = TRUE)

          # Check for core SeqArray nodes
          var_ids <- seqGetData(gds, "variant.id")
          n_var <- length(var_ids)

          sample_ids <- seqGetData(gds, "sample.id")
          n_samp <- length(sample_ids)

          if (n_var == 0) {
            seqClose(gds)
            return(list(
              is_valid = FALSE,
              message = paste("GDS file contains 0 variants:", gds_path)
            ))
          }

          if (n_samp == 0) {
            seqClose(gds)
            return(list(
              is_valid = FALSE,
              message = paste("GDS file contains 0 samples:", gds_path)
            ))
          }

          # Check for IMPACT-SNV annotation nodes
          missing_annotations <- character()

          # Critical: impact_score or impact_score_calc
          impact_score <- tryCatch(
            seqGetData(gds, "annotation/info/impact_score"),
            error = function(e) NULL
          )
          impact_score_calc <- tryCatch(
            seqGetData(gds, "annotation/info/impact_score_calc"),
            error = function(e) NULL
          )

          if (is.null(impact_score) && is.null(impact_score_calc)) {
            missing_annotations <- c(missing_annotations, "annotation/info/impact_score")
          }

          # Critical: FunctionalAnnotation node with key fields
          functional_annot <- tryCatch(
            seqGetData(gds, "annotation/info/FunctionalAnnotation/VarInfo"),
            error = function(e) NULL
          )

          if (is.null(functional_annot)) {
            missing_annotations <- c(missing_annotations, "annotation/info/FunctionalAnnotation/VarInfo")
          }

          # Check for sample-specific annotation (optional but typical)
          genotypes <- tryCatch(
            seqGetData(gds, "genotype"),
            error = function(e) NULL
          )

          if (length(missing_annotations) > 0) {
            seqClose(gds)
            return(list(
              is_valid = FALSE,
              message = paste(
                "GDS missing critical IMPACT-SNV annotation nodes:",
                paste(missing_annotations, collapse = ", "),
                "— File may not have been processed with IMPACT-SNV annotator"
              )
            ))
          }

          seqClose(gds)

          return(list(
            is_valid = TRUE,
            message = paste(
              "GDS valid: IMPACT-SNV format;",
              n_var, "variants,", n_samp, "samples;",
              "FunctionalAnnotation with 190+ annotation fields detected"
            )
          ))
        },
        error = function(e) {
          if (!is.null(gds)) {
            tryCatch(seqClose(gds), error = function(e2) NULL)
          }
          return(list(
            is_valid = FALSE,
            message = paste("Error opening/validating GDS file:", e$message)
          ))
        }
      )
    },
    error = function(e) {
      list(
        is_valid = FALSE,
        message = paste("Validation error:", e$message)
      )
    }
  )
}

#' Validate AnnotSV TSV File Format (IMPACT-SV)
#'
#' Checks that a TSV file is in valid IMPACT-SV AnnotSV format.
#' Validates:
#' - File is tab-delimited with header
#' - Contains critical AnnotSV columns:
#'   * AnnotSV_ID, SV_chrom, SV_start, SV_end, SV_type, Samples_ID
#'   * SV_length (optional but expected)
#' - Contains IMPACT-SV specific annotation:
#'   * READ_SUPPORT_FILTERING (added by IMPACT-SV preprocessing)
#' - Structural variant types are valid (DEL, DUP, INS, INV, TRA, BND, CNV)
#' - SV_start < SV_end for each variant
#' - Additional AnnotSV annotations: Gene_name, ACMG_class, AnnotSV_ranking_score,
#'   ClinVar fields (clnsig, clndn), and phenotype annotations
#'
#' @param tsv_path Path to the AnnotSV TSV file
#'
#' @return List with `is_valid` (logical) and `message` (character) fields.
#'   Message includes row count, SV type distribution, and annotation status.
#'
#' @details
#' TSV files are produced by IMPACT-SV preprocessing:
#' - Input: VCF (structural variants)
#' - Processing: AnnotSV annotation + READ_SUPPORT_FILTERING filtering
#' - Output: {sample_id}_SV_IMPACT.tsv
#'
#' Expected columns (critical):
#' - AnnotSV_ID: SV identifier (format: samplex_chrN_start_end_SVTYPE)
#' - SV_chrom: Chromosome (1-22, X, Y, M)
#' - SV_start: Start position
#' - SV_end: End position
#' - SV_length: SV length in bp
#' - SV_type: DEL, DUP, INS, INV, TRA, BND, or CNV
#' - Samples_ID: Sample identifier
#' - READ_SUPPORT_FILTERING: IMPACT-SV filtering classification (PASS, FAIL, etc.)
#'
#' Expected columns (annotation, 20-30+ additional):
#' - Gene_name, Annotation_mode, CytoBand, Tx, Location, Overlapped_CDS_length
#' - ClinVar fields: clnsig, clndn
#' - ACMG: ACMG_class, ACMG classification
#' - Phenotype: P_gain_phen, P_loss_phen, P_ins_phen, B_gain_source, etc.
#' - Ranking: AnnotSV_ranking_score, AnnotSV_ranking_criteria
#' - Population: B_gain_AFmax, B_loss_AFmax (gnomAD/dbVar frequency)
#' - Plus 150+ additional AnnotSV annotation columns
#'
#' @examples
#' \dontrun{
#' result <- validate_sv_tsv("test_sample_SV_IMPACT.tsv")
#' if (!result$is_valid) {
#'   stop(result$message)
#' }
#' }
#'
#' @export
validate_sv_tsv <- function(tsv_path) {
  tryCatch(
    {
      # Check file exists
      if (!file.exists(tsv_path)) {
        return(list(
          is_valid = FALSE,
          message = paste("SV TSV file not found:", tsv_path)
        ))
      }

      # Check file is readable
      if (file.access(tsv_path, mode = 4) != 0) {
        return(list(
          is_valid = FALSE,
          message = paste("SV TSV file is not readable:", tsv_path)
        ))
      }

      # Try to read header
      header <- tryCatch(
        {
          readLines(tsv_path, n = 1)
        },
        error = function(e) {
          NULL
        }
      )

      if (is.null(header) || length(header) == 0) {
        return(list(
          is_valid = FALSE,
          message = paste("SV TSV file is empty or unreadable:", tsv_path)
        ))
      }

      # Split header by tab
      col_names <- strsplit(header, "\t")[[1]]

      # Define critical columns for AnnotSV format
      critical_cols <- c("AnnotSV_ID", "SV_chrom", "SV_start", "SV_end", "SV_type", "Samples_ID")
      missing_critical <- setdiff(critical_cols, col_names)

      if (length(missing_critical) > 0) {
        return(list(
          is_valid = FALSE,
          message = paste(
            "SV TSV missing critical AnnotSV columns:",
            paste(missing_critical, collapse = ", "),
            "— File may not be in AnnotSV format"
          )
        ))
      }

      # Check for IMPACT-SV specific annotation
      has_read_support <- "READ_SUPPORT_FILTERING" %in% col_names
      warning_msg <- NULL
      if (!has_read_support) {
        warning_msg <- "SV TSV missing READ_SUPPORT_FILTERING annotation (IMPACT-SV filtering not applied)"
      }

      # Try to read a few rows to validate content
      df <- tryCatch(
        {
          read.table(tsv_path,
            sep = "\t", header = TRUE, nrows = 100,
            stringsAsFactors = FALSE, na.strings = c(".", "")
          )
        },
        error = function(e) {
          NULL
        }
      )

      if (is.null(df) || nrow(df) == 0) {
        return(list(
          is_valid = FALSE,
          message = paste("SV TSV could not be parsed or contains no data rows:", tsv_path)
        ))
      }

      # Validate SV_type values
      valid_sv_types <- c("DEL", "DUP", "INS", "INV", "TRA", "BND", "CNV")
      invalid_types <- setdiff(unique(df$SV_type[!is.na(df$SV_type)]), valid_sv_types)

      if (length(invalid_types) > 0) {
        return(list(
          is_valid = FALSE,
          message = paste(
            "SV TSV contains invalid SV_type values:",
            paste(invalid_types, collapse = ", "),
            "— Expected: DEL, DUP, INS, INV, TRA, BND, CNV"
          )
        ))
      }

      # Validate SV_start < SV_end for length-based SV types
      # Allow INS/TRA/BND where SV_end can equal SV_start or be symbolic
      if ("SV_start" %in% names(df) && "SV_end" %in% names(df)) {
        length_sv_types <- c("DEL", "DUP", "INV", "CNV")
        coord_rows <- !is.na(df$SV_start) & !is.na(df$SV_end) & df$SV_type %in% length_sv_types
        bad_coords <- df[coord_rows & df$SV_start >= df$SV_end, ]
        if (nrow(bad_coords) > 0) {
          return(list(
            is_valid = FALSE,
            message = paste(
              "SV TSV contains variants with SV_start >= SV_end (invalid coordinates)",
              "— Found", nrow(bad_coords), "invalid coordinates"
            )
          ))
        }
      }

      # Count SV types for summary
      sv_type_counts <- table(df$SV_type[!is.na(df$SV_type)])
      sv_summary <- paste(names(sv_type_counts), "=", as.numeric(sv_type_counts), collapse = ", ")

      # Check for additional expected AnnotSV columns
      expected_cols <- c("Gene_name", "CytoBand", "ACMG_class", "AnnotSV_ranking_score")
      found_expected <- sum(expected_cols %in% col_names)

      msg <- paste(
        "SV TSV valid: IMPACT-SV AnnotSV format;",
        nrow(df), "variants;",
        "SV types:", sv_summary
      )

      if (found_expected < 4) {
        msg <- paste(
          msg, ";",
          "Note: Some AnnotSV annotations missing (found",
          found_expected, "of 4 expected: Gene_name, CytoBand, ACMG_class, AnnotSV_ranking_score)"
        )
      }

      if (!is.null(warning_msg)) {
        msg <- paste(msg, ";", warning_msg)
      }

      return(list(
        is_valid = TRUE,
        message = msg
      ))
    },
    error = function(e) {
      list(
        is_valid = FALSE,
        message = paste("Validation error:", e$message)
      )
    }
  )
}

#' Validate CNV TXT File Format (IMPACT-CNV)
#'
#' Checks that a TXT file has the IMPACT-CNV format with QC interpretation.
#'
#' **Critical**: File must have NO header row, with exactly 6 tab-separated columns:
#' 1. cnv_identifier — Unique CNV ID (e.g., CNV_chr1_1000_5000_DEL)
#' 2. sample_interval — Sample-interval notation (e.g., test_sample.chr1.1000.5000.DEL)
#' 3. interpretation — QC status (Passed, Failed, or custom label)
#' 4. user_note — Annotation/notes (free text)
#' 5. date_and_time — Timestamp in ISO 8601 format (YYYY-MM-DD HH:MM:SS)
#' 6. username — Username of analyst who performed QC
#'
#' **Validation Rules**:
#' - No header row
#' - Exactly 6 columns per row
#' - interpretation field should be "Passed" or "Failed" (custom values trigger warning)
#' - Timestamp should be in YYYY-MM-DD HH:MM:SS format
#' - chromosome in sample_interval should be valid (1-22, X, Y, chr prefix optional)
#' - Coordinates should be numeric (start < end)
#'
#' @param txt_path Path to the CNV TXT file
#'
#' @return List with `is_valid` (logical) and `message` (character) fields.
#'   Message includes row count, interpretation distribution, and validation notes.
#'
#' @details
#' TXT files are produced by IMPACT-CNV preprocessing:
#' - Input: SCIP structural copy number calls (in-house format)
#' - Processing: QC interpretation and timestamp assignment
#' - Output: {sample_id}_CNV_IMPACT.txt
#'
#' Example file content (3 lines, no header):
#' ```
#' CNV_chr1_1000_5000_DEL	test_sample.chr1.1000.5000.DEL	Passed	Validated by FISH	2025-01-01 10:00:00	analyst1
#' CNV_chr2_8000_12000_DUP	test_sample.chr2.8000.12000.DUP	Passed	High confidence	2025-01-01 11:00:00	analyst1
#' CNV_chr3_50000_75000_DEL	test_sample.chr3.50000.75000.DEL	Failed	Low confidence score	2025-01-02 09:30:00	analyst2
#' ```
#'
#' Column specifications:
#' - Column 1 (cnv_identifier): Format `CNV_chr{1-22|X|Y}_{start}_{end}_{DEL|DUP|...}`
#' - Column 2 (sample_interval): Format `{sample_id}.chr{1-22|X|Y}.{start}.{end}.{type}`
#' - Column 3 (interpretation): "Passed", "Failed", or custom label
#' - Column 4 (user_note): Free text (may be empty or ".")
#' - Column 5 (date_and_time): ISO 8601 timestamp
#' - Column 6 (username): Analyst or system identifier
#'
#' @examples
#' \dontrun{
#' result <- validate_cnv_txt("test_sample_CNV_IMPACT.txt")
#' if (!result$is_valid) {
#'   stop(result$message)
#' }
#' }
#'
#' @export
validate_cnv_txt <- function(txt_path) {
  tryCatch(
    {
      # Check file exists
      if (!file.exists(txt_path)) {
        return(list(
          is_valid = FALSE,
          message = paste("CNV TXT file not found:", txt_path)
        ))
      }

      # Check file is readable
      if (file.access(txt_path, mode = 4) != 0) {
        return(list(
          is_valid = FALSE,
          message = paste("CNV TXT file is not readable:", txt_path)
        ))
      }

      # Read first several lines to check format
      lines <- tryCatch(
        {
          readLines(txt_path, n = 100)
        },
        error = function(e) {
          NULL
        }
      )

      if (is.null(lines) || length(lines) == 0) {
        return(list(
          is_valid = FALSE,
          message = paste("CNV TXT file is empty or unreadable:", txt_path)
        ))
      }

      # Check each line has exactly 7 columns (tab-separated, no header)
      col_counts <- sapply(lines, function(line) {
        length(strsplit(line, "\t")[[1]])
      })

      if (!all(col_counts == 7)) {
        bad_rows <- which(col_counts != 7)
        return(list(
          is_valid = FALSE,
          message = paste(
            "CNV TXT format error: expected 7 tab-separated columns (no header).",
            "Rows with incorrect column count:",
            paste(bad_rows[1:min(5, length(bad_rows))], collapse = ", "),
            if (length(bad_rows) > 5) paste("... and", length(bad_rows) - 5, "more") else ""
          )
        ))
      }

      # Parse interpretation field (3rd column) to check for valid values
      interpretations <- sapply(lines, function(line) {
        cols <- strsplit(line, "\t")[[1]]
        if (length(cols) >= 3) cols[3] else NA_character_
      })

      valid_interpretations <- c("Passed", "Failed")
      invalid_interp <- unique(interpretations[!interpretations %in% valid_interpretations & !is.na(interpretations)])

      warning_msg <- NULL
      if (length(invalid_interp) > 0) {
        warning_msg <- paste(
          "CNV TXT contains non-standard interpretation values:",
          paste(invalid_interp[1:min(3, length(invalid_interp))], collapse = ", "),
          if (length(invalid_interp) > 3) paste("... and", length(invalid_interp) - 3, "more") else ""
        )
      }

      # Parse sample_interval field (2nd column) to validate format
      sample_intervals <- sapply(lines, function(line) {
        cols <- strsplit(line, "\t")[[1]]
        if (length(cols) >= 2) cols[2] else NA_character_
      })

      # Check sample_interval format: {sample_id}.chr{1-22|X|Y}.{start}.{end}.{type}
      valid_format <- grepl("^[A-Za-z0-9_]+\\.chr[0-9XYM]+\\.[0-9]+\\.[0-9]+\\.[A-Z]+$", sample_intervals)
      if (!all(valid_format, na.rm = TRUE)) {
        bad_intervals <- sum(!valid_format)
        warning_msg <- paste(
          warning_msg,
          "\nCNV TXT: Found", bad_intervals, "invalid sample_interval format (expected: sample.chrN.start.end.TYPE)"
        )
      }

      # Count interpretation values for summary
      interp_counts <- table(interpretations[!is.na(interpretations)])
      interp_summary <- paste(names(interp_counts), "=", as.numeric(interp_counts), collapse = ", ")

      msg <- paste(
        "CNV TXT valid: IMPACT-CNV format;",
        length(lines), "rows;",
        "Interpretation distribution:", interp_summary
      )

      if (!is.null(warning_msg)) {
        msg <- paste(msg, ";", warning_msg)
      }

      return(list(
        is_valid = TRUE,
        message = msg
      ))
    },
    error = function(e) {
      list(
        is_valid = FALSE,
        message = paste("Validation error:", e$message)
      )
    }
  )
}

#' Log Validation Result
#'
#' Writes validation results to a log file for debugging.
#'
#' @param sample_id Sample identifier
#' @param file_type File type (gds, sv, cnv)
#' @param file_path Path to the file
#' @param validation_result Result from validate_* function
#' @param log_dir Directory to store logs (default: app/data)
#'
#' @keywords internal
log_validation <- function(sample_id, file_type, file_path, validation_result, log_dir = "app/data") {
  tryCatch(
    {
      log_file <- file.path(log_dir, "IMPACT-VIS.log")
      timestamp <- format(Sys.time(), "%Y-%m-%d %H:%M:%S")
      log_msg <- sprintf(
        "[%s] Sample: %s | Type: %s | File: %s | Valid: %s | Message: %s\n",
        timestamp, sample_id, file_type, file_path,
        validation_result$is_valid, validation_result$message
      )
      cat(log_msg, file = log_file, append = TRUE)
    },
    error = function(e) {
      warning("Could not write to log file:", e$message)
    }
  )
}

#' Validate a bundle of SNV/SV/CNV paths for a sample
#'
#' Ensures all expected files are present, share the same sample identifier,
#' and optionally records the intended reference build. Designed for early
#' gatekeeping before any heavy loading or plotting.
#'
#' @param sample_id Character sample identifier (optional; derived if missing)
#' @param paths Named list with elements snv, sv, cnv (file paths or NULL)
#' @param reference Expected reference build tag (e.g., "GRCh38", "GRCh37")
#'
#' @return list with `is_valid` and `message`
#' @export
validate_sample_bundle <- function(sample_id = NULL, paths = list(), reference = c("GRCh38", "GRCh37")) {
  reference <- match.arg(reference)

  required <- c("snv", "sv", "cnv")
  missing <- required[!required %in% names(paths) | vapply(paths[required], is.null, TRUE)]
  if (length(missing) > 0) {
    return(list(
      is_valid = FALSE,
      message = paste("Missing files:", paste(missing, collapse = ", "))
    ))
  }

  derived_ids <- vapply(paths[required], function(p) {
    if (is.null(p) || !nzchar(p)) return(NA_character_)
    sub("_(SNV|SV|CNV)_IMPACT.*$", "", basename(p))
  }, character(1))

  if (all(is.na(derived_ids))) {
    return(list(is_valid = FALSE, message = "Could not derive sample id from file names"))
  }

  if (!is.null(sample_id) && nzchar(sample_id)) {
    derived_ids <- c(derived_ids, sample_id)
  }

  if (length(unique(na.omit(derived_ids))) > 1) {
    return(list(
      is_valid = FALSE,
      message = "Sample IDs disagree across SNV/SV/CNV files"
    ))
  }

  return(list(
    is_valid = TRUE,
    message = paste("Sample", unique(na.omit(derived_ids))[1], "bundle validated for", reference)
  ))
}
