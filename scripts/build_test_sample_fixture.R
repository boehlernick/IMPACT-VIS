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
  gdsfmt[closefn.gds, index.gdsn, objdesp.gdsn, openfn.gds, write.gdsn],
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
  seqSetFilter(g, variant.id = variant_ids, verbose = FALSE)
  seqExport(g, out.fn = out_path, verbose = FALSE)
  out_path
}

rename_sample_ids <- function(gds_path) {
  h <- openfn.gds(gds_path, readonly = FALSE)
  on.exit(closefn.gds(h), add = TRUE)
  node <- index.gdsn(h, "sample.id", silent = TRUE)
  if (is.null(node)) {
    return(invisible(NULL))
  }
  dims <- objdesp.gdsn(node)$dim
  n <- if (length(dims) == 0) 0 else dims[1]
  if (n <= 0) {
    return(invisible(NULL))
  }
  new_ids <- sprintf("test_sample_%02d", seq_len(n))
  write.gdsn(node, new_ids)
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

build_test_gds <- function(gds_files, max_files = 6L, per_file = 10L) {
  if (length(gds_files) == 0) stop("No GDS files found in ", source_dir)
  gds_sel <- head(gds_files, max_files)

  tmp_dir <- path(tempdir(), "test_sample_gds")
  dir_create(tmp_dir, recurse = TRUE)

  subset_paths <- c()
  for (fp in gds_sel) {
    vids <- sample_variant_ids(fp, max_variants = per_file)
    if (length(vids) == 0) next
    out_fp <- path(tmp_dir, paste0(path_file(path_ext_remove(fp)), "_subset.gds"))
    subset_paths <- c(subset_paths, subset_gds(fp, vids, out_fp))
  }

  subset_paths <- compact(subset_paths)
  merge_subsets(subset_paths, test_paths$gds)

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
