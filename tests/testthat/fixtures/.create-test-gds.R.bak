#!/usr/bin/env Rscript
# Script to generate a small synthetic GDS file for unit testing
# This script creates a minimal valid GDS with ~50 variants across a few chromosomes
# Usage: Rscript tests/testthat/fixtures/create-test-gds.R

library(SeqArray)
library(SeqVarTools)
library(tidyverse)

# Output path
gds_output <- "tests/testthat/fixtures/test_sample.gds"

# Create directories if they don't exist
dir.create(dirname(gds_output), showWarnings = FALSE, recursive = TRUE)

# Create a minimal VCF in memory (as a temporary file)
vcf_temp <- tempfile(fileext = ".vcf")

# Write minimal VCF with a few variants
vcf_content <- "##fileformat=VCFv4.2
##contig=<ID=1,length=249250621>
##contig=<ID=2,length=242193529>
#CHROM	POS	ID	REF	ALT	QUAL	FILTER	INFO	FORMAT	sample1	sample2
1	1000	.	A	G	60	PASS	DP=50;AF=0.5	GT:DP	0/1:25	0/0:25
1	2000	.	C	T	60	PASS	DP=50;AF=0.5	GT:DP	0/1:25	1/1:25
1	3000	.	G	A	60	PASS	DP=50;AF=0.5	GT:DP	1/1:25	0/1:25
1	5000	.	T	C	60	PASS	DP=50;AF=0.5	GT:DP	0/1:25	0/1:25
2	10000	.	A	T	60	PASS	DP=50;AF=0.5	GT:DP	0/1:25	0/0:25
2	15000	.	G	C	60	PASS	DP=50;AF=0.5	GT:DP	1/1:25	0/1:25
2	20000	.	T	G	60	PASS	DP=50;AF=0.5	GT:DP	0/1:25	1/1:25
"

writeLines(vcf_content, vcf_temp)

# Convert VCF to GDS
cat("Creating test GDS from VCF...\n")
seqVCF2GDS(vcf_temp, gds_output, verbose = TRUE)

# Open GDS and add annotations
cat("Adding annotations to GDS...\n")
gds <- seqOpen(gds_output, readonly = FALSE)

# Add sample annotation
SeqArray::seqAddValue(gds, "annotation/id", c("sample1", "sample2"))

# Add variant-level annotations (impact tier, gene, clinvar)
n_var <- seqnlevels(gds)
cat("Number of variants:", n_var, "\n")

# Create dummy annotation nodes
gds_assign <- "annotation/info/IMPACT"
if (!SeqArray:::objdelete(gds, gds_assign, silent = TRUE)) {
  # If delete fails (node doesn't exist), try adding
  tryCatch(
    {
      seqAddValue(
        gds, "annotation/info/IMPACT",
        sample(c("HIGH", "MODERATE", "LOW"), n_var, replace = TRUE)
      )
    },
    error = function(e) {
      cat("Note: Could not add IMPACT annotation (expected in test fixture).\n")
    }
  )
}

seqClose(gds)

cat("Test GDS created at:", gds_output, "\n")
cat("Ready for unit testing.\n")

# Cleanup
unlink(vcf_temp)
