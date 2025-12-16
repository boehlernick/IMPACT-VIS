#!/usr/bin/env Rscript
# Build a small anonymized test_sample from existing IMPACT data in app/data
# (not app/data/deaf). The script samples unlinked SNV, SV, and CNV records from
# multiple real samples, rewrites sample identifiers to synthetic placeholders,
# and emits:
#   app/data/test_sample_SNV_IMPACT.gds
#   app/data/test_sample_SNV_IMPACT.gds_variant_states.rds (empty placeholder)
#   app/data/test_sample_SV_IMPACT.tsv
#   app/data/test_sample_CNV_IMPACT.txt
#
# Usage (from repo root):
#   Rscript scripts/build_test_sample_fixture.R
#
# Notes:
# - Requires SeqArray and readr.
# - Only reads from app/data and ignores app/data/deaf.
# - Keeps the source files untouched.
# - Sampling uses a fixed seed for reproducibility.

box::use(
  SeqArray[seqClose, seqExport, seqGetData, seqMerge, seqOpen, seqSetFilter],
  gdsfmt[add.gdsn, closefn.gds, delete.gdsn, index.gdsn, objdesp.gdsn, openfn.gds, read.gdsn, sync.gds, write.gdsn],
  fs[dir_create, dir_exists, dir_ls, file_copy, path, path_ext_remove, path_file],
  purrr[compact],
  readr[read_delim, read_tsv, write_delim, write_tsv],
  stats[runif],
  stringr[str_detect],
)

set.seed(1337)

# Paths ----------------------------------------------------------------------
source_dir <- path("app", "data")
output_prefix <- path(source_dir, "test_sample")

test_paths <- list(
  gds = paste0(output_prefix, "_SNV_IMPACT.gds"),
  sv = paste0(output_prefix, "_SV_IMPACT.tsv"),
  cnv = paste0(output_prefix, "_CNV_IMPACT.txt"),
  states = paste0(output_prefix, "_SNV_IMPACT.gds_variant_states.rds")
)

guard_source_dir <- function() {
  if (!dir_exists(source_dir)) {
    stop("Source directory does not exist: ", source_dir)
  }
  if (str_detect(source_dir, "deaf$")) {
    stop("Refusing to read from app/data/deaf; set source_dir to app/data")
  }
}

list_inputs <- function() {
  guard_source_dir()
  list(
    gds = dir_ls(source_dir, glob = "*_SNV_IMPACT.gds", type = "file"),
    sv = dir_ls(source_dir, glob = "*_SV_IMPACT.tsv", type = "file"),
    cnv = dir_ls(source_dir, glob = "*_CNV_IMPACT.txt", type = "file")
  )
}

# GDS helpers ----------------------------------------------------------------
sample_variant_ids_stratified <- function(gds_path, tier3 = 10L, tier2 = 5L, 
                                           pathogenic = 2L, tier4 = 12L, 
                                           min_spacing_bp = 5e5) {
  g <- seqOpen(gds_path, allow.duplicate = TRUE)
  on.exit(seqClose(g), add = TRUE)
  
  vids <- seqGetData(g, "variant.id")
  chr <- seqGetData(g, "chromosome")
  pos <- as.numeric(seqGetData(g, "position"))
  
  # Get tier info
  tier <- seqGetData(g, "annotation/info/tier")
  
  # Get clnsig pathogenic flag
  path_node <- index.gdsn(g, "annotation/info/clnsig_flags/pathogenic", silent = TRUE)
  is_path <- if (!is.null(path_node)) {
    seqGetData(g, "annotation/info/clnsig_flags/pathogenic")
  } else {
    rep(FALSE, length(vids))
  }
  
  # Helper to sample from pool with spacing
  sample_with_spacing <- function(pool_idx, n) {
    if (length(pool_idx) == 0 || n <= 0) return(integer())
    # Shuffle pool
    pool_idx <- sample(pool_idx)
    picked <- integer()
    for (idx in pool_idx) {
      c_chr <- as.character(chr[idx])
      c_pos <- pos[idx]
      prev <- last_pos[[c_chr]]
      if (!is.null(prev) && abs(c_pos - prev) < min_spacing_bp) next
      picked <- c(picked, vids[idx])
      last_pos[[c_chr]] <<- c_pos
      if (length(picked) >= n) break
    }
    picked
  }
  
  last_pos <- list()
  picked <- integer()
  
  # Sample pathogenic first (highest priority)
  path_pool <- which(is_path == TRUE)
  if (length(path_pool) > 0) {
    picked <- c(picked, sample_with_spacing(path_pool, pathogenic))
  }
  
  # Then tier 2
  t2_pool <- which(!is.na(tier) & tier == 2 & !is_path)
  if (length(t2_pool) > 0) {
    picked <- c(picked, sample_with_spacing(t2_pool, tier2))
  }
  
  # Then tier 3
  t3_pool <- which(!is.na(tier) & tier == 3 & !is_path)
  if (length(t3_pool) > 0) {
    picked <- c(picked, sample_with_spacing(t3_pool, tier3))
  }
  
  # Finally tier 4
  t4_pool <- which(!is.na(tier) & tier == 4 & !is_path)
  if (length(t4_pool) > 0) {
    picked <- c(picked, sample_with_spacing(t4_pool, tier4))
  }
  
  unique(picked)
}

sample_variant_ids <- function(gds_path, max_variants = 12L, min_spacing_bp = 5e5) {
  g <- seqOpen(gds_path, allow.duplicate = TRUE)
  on.exit(seqClose(g), add = TRUE)
  vids <- seqGetData(g, "variant.id")
  chr <- seqGetData(g, "chromosome")
  pos <- as.numeric(seqGetData(g, "position"))
  ord <- order(runif(length(vids)))

  picked <- integer()
  last_pos <- list()
  for (idx in ord) {
    c_chr <- as.character(chr[idx])
    c_pos <- pos[idx]
    prev <- last_pos[[c_chr]]
    if (!is.null(prev) && abs(c_pos - prev) < min_spacing_bp) {
      next
    }
    picked <- c(picked, vids[idx])
    last_pos[[c_chr]] <- c_pos
    if (length(picked) >= max_variants) break
  }
  picked
}

subset_gds <- function(gds_path, variant_ids, out_path) {
  g <- seqOpen(gds_path, allow.duplicate = TRUE)
  on.exit(seqClose(g), add = TRUE)
  if (length(variant_ids) == 0) return(NULL)
  
  # Get chr/pos for sorting
  all_vids <- seqGetData(g, "variant.id")
  all_chr <- seqGetData(g, "chromosome")
  all_pos <- seqGetData(g, "position")
  
  # Match requested IDs and sort
  idx <- match(variant_ids, all_vids)
  idx <- idx[!is.na(idx)]
  
  chr_subset <- all_chr[idx]
  pos_subset <- all_pos[idx]
  vids_subset <- all_vids[idx]
  
  # Sort by chromosome (as factor) then position
  # Chromosomes can be character ("1", "2", ..., "X") or numeric
  chr_levels <- c(as.character(1:22), "X", "Y", "MT", "M")
  chr_factor <- factor(chr_subset, levels = chr_levels)
  ord <- order(chr_factor, pos_subset)
  sorted_vids <- vids_subset[ord]
  
  # Verify sorting
  sorted_chr <- chr_subset[ord]
  sorted_pos <- pos_subset[ord]
  cat(sprintf("    Sorted %d variants: chr %s:%d to %s:%d\n", 
              length(sorted_vids), sorted_chr[1], sorted_pos[1], 
              sorted_chr[length(sorted_chr)], sorted_pos[length(sorted_pos)]))
  
  # Filter and export with sorted IDs
  seqSetFilter(g, variant.id = sorted_vids, verbose = FALSE)
  seqExport(g, out.fn = out_path, verbose = FALSE)
  out_path
}

rename_sample_ids <- function(gds_path) {
  h <- openfn.gds(gds_path, readonly = FALSE)
  on.exit(closefn.gds(h), add = TRUE)
  node <- index.gdsn(h, "sample.id", silent = TRUE)
  if (is.null(node)) {
    cat("  Warning: sample.id not found\n")
    return(invisible(NULL))
  }
  dims <- objdesp.gdsn(node)$dim
  n <- if (length(dims) == 0) 0 else dims[1]
  if (n <= 0) {
    cat("  Warning: sample.id has no dimensions\n")
    return(invisible(NULL))
  }
  # Use simple "test_sample" for single sample, numbered for multiple
  if (n == 1) {
    new_ids <- "test_sample"
  } else {
    new_ids <- sprintf("test_sample_%02d", seq_len(n))
  }
  cat(sprintf("  Renaming %d sample(s) to: %s\n", n, paste(new_ids, collapse=", ")))
  
  # Delete old node (to bypass compression issues) and create new one
  delete.gdsn(node)
  add.gdsn(h, "sample.id", new_ids)
  sync.gds(h)
  
  # Verify the change
  verify_node <- index.gdsn(h, "sample.id", silent = TRUE)
  verify_ids <- read.gdsn(verify_node)
  cat(sprintf("  Verified: %s\n", paste(verify_ids, collapse=", ")))
  invisible(NULL)
}

merge_subsets <- function(subset_paths, out_path) {
  if (length(subset_paths) == 0) return(NULL)
  if (length(subset_paths) == 1) {
    file_copy(subset_paths[[1]], out_path, overwrite = TRUE)
  } else {
    seqMerge(subset_paths, out.fn = out_path, verbose = FALSE)
  }
  rename_sample_ids(out_path)
  out_path
}

build_test_gds <- function(gds_files, max_files = 1L) {
  if (length(gds_files) == 0) stop("No GDS files found in ", source_dir)
  # Use just one file with more variants to avoid seqMerge issues
  gds_sel <- head(gds_files, max_files)

  tmp_dir <- path(tempdir(), "test_sample_gds")
  dir_create(tmp_dir, recurse = TRUE)

  subset_paths <- c()
  for (i in seq_along(gds_sel)) {
    fp <- gds_sel[i]
    cat(sprintf("Processing GDS %d/%d: %s\n", i, length(gds_sel), path_file(fp)))
    flush.console()
    # Sample more variants from single file: tier3=10, tier2=5, pathogenic=2, tier4=43
    # Total target ~60 variants
    vids <- sample_variant_ids_stratified(fp, tier3 = 10L, tier2 = 5L, 
                                           pathogenic = 2L, tier4 = 43L)
    cat(sprintf("  Sampled %d variants\n", length(vids)))
    flush.console()
    if (length(vids) == 0) next
    cat("  Exporting subset...\n")
    flush.console()
    out_fp <- path(tmp_dir, paste0(path_file(path_ext_remove(fp)), "_subset.gds"))
    subset_paths <- c(subset_paths, subset_gds(fp, vids, out_fp))
    cat("  Done\n")
    flush.console()
  }

  subset_paths <- compact(subset_paths)
  cat(sprintf("Using %d subset file(s)\n", length(subset_paths)))
  flush.console()
  
  if (length(subset_paths) == 1) {
    # Single file - just copy and rename samples
    file_copy(subset_paths[[1]], test_paths$gds, overwrite = TRUE)
    rename_sample_ids(test_paths$gds)
  } else {
    # Multiple files - merge (may fail if sorting issues persist)
    merge_subsets(subset_paths, test_paths$gds)
  }

  # placeholder RDS so variant modal has a writable target
  saveRDS(list(), test_paths$states)
}

# SV helpers -----------------------------------------------------------------
rename_gt_column <- function(df, replacement = "test_sample") {
  fmt_idx <- match("FORMAT", names(df))
  if (is.na(fmt_idx) || fmt_idx >= ncol(df)) return(df)
  tgt <- fmt_idx + 1L
  names(df)[tgt] <- replacement
  df
}

rewrite_annot_id <- function(df) {
  if (!all(c("SV_chrom", "SV_start", "SV_end", "SV_type") %in% names(df))) {
    return(df)
  }
  df$AnnotSV_ID <- sprintf(
    "TEST_%s_%s_%s_%s_%03d",
    df$SV_chrom,
    df$SV_start,
    df$SV_end,
    df$SV_type,
    seq_len(nrow(df))
  )
  df
}

build_test_sv <- function(sv_files, max_rows = 60L, per_file = 20L) {
  if (length(sv_files) == 0) {
    warning("No SV files found; skipping SV fixture")
    return(NULL)
  }

  pieces <- list()
  for (fp in sv_files) {
    df <- read_tsv(fp, show_col_types = FALSE, progress = FALSE)
    take <- min(per_file, nrow(df))
    if (take == 0) next
    idx <- sample(seq_len(nrow(df)), take)
    part <- df[idx, , drop = FALSE]
    part$Samples_ID <- "test_sample"
    part <- rename_gt_column(part)
    part <- rewrite_annot_id(part)
    pieces[[length(pieces) + 1L]] <- part
  }

  if (length(pieces) == 0) {
    warning("No SV rows sampled; skipping SV fixture")
    return(NULL)
  }

  merged <- do.call(rbind, pieces)
  if (nrow(merged) > max_rows) {
    keep <- sample(seq_len(nrow(merged)), max_rows)
    merged <- merged[keep, , drop = FALSE]
  }
  write_tsv(merged, test_paths$sv)
}

# CNV helpers ----------------------------------------------------------------
rewrite_cnv_interval <- function(interval_str, sample_id = "test_sample") {
  parts <- unlist(strsplit(interval_str, "\\."))
  if (length(parts) < 5) return(interval_str)
  parts[1] <- sample_id
  paste(parts, collapse = ".")
}

build_test_cnv <- function(cnv_files, max_rows = 40L, per_file = 10L) {
  if (length(cnv_files) == 0) {
    warning("No CNV files found; skipping CNV fixture")
    return(NULL)
  }

  col_names <- c("CNV_Identifier", "Sample_Interval", "Interpretation",
    "User_Note", "Date_Time", "Username")

  pieces <- list()
  for (fp in cnv_files) {
    df <- read_delim(fp, delim = "\t", col_names = col_names,
      col_types = readr::cols(), progress = FALSE, show_col_types = FALSE)
    take <- min(per_file, nrow(df))
    if (take == 0) next
    idx <- sample(seq_len(nrow(df)), take)
    part <- df[idx, , drop = FALSE]
    part$Sample_Interval <- vapply(
      part$Sample_Interval,
      rewrite_cnv_interval,
      character(1),
      sample_id = "test_sample"
    )
    pieces[[length(pieces) + 1L]] <- part
  }

  if (length(pieces) == 0) {
    warning("No CNV rows sampled; skipping CNV fixture")
    return(NULL)
  }

  merged <- do.call(rbind, pieces)
  if (nrow(merged) > max_rows) {
    keep <- sample(seq_len(nrow(merged)), max_rows)
    merged <- merged[keep, , drop = FALSE]
  }
  write_delim(merged, test_paths$cnv, delim = "\t", col_names = FALSE)
}

# Orchestration --------------------------------------------------------------
main <- function() {
  inputs <- list_inputs()
  dir_create(path(source_dir), recurse = TRUE)
  message("Building test_sample fixtures in ", source_dir)

  build_test_gds(inputs$gds)
  build_test_sv(inputs$sv)
  build_test_cnv(inputs$cnv)

  message("Done. Files written to:")
  message("  ", test_paths$gds)
  message("  ", test_paths$sv)
  message("  ", test_paths$cnv)
  message("  ", test_paths$states)
}

if (identical(sys.nframe(), 0L)) {
  main()
}
