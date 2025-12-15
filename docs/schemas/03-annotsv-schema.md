# IMPACT-VIS AnnotSV Schema Documentation

## Overview

This document provides detailed specification of the IMPACT-VIS AnnotSV TSV schema for structural variant (SV) data. The schema is based on AnnotSV format enriched with IMPACT-SV preprocessing annotations.

**Format**: Tab-separated values (TSV) with header row  
**File naming**: `{sample_id}_SV_IMPACT.tsv`  
**Producer**: IMPACT-SV pipeline (AnnotSV + READ_SUPPORT_FILTERING)  
**Total columns**: 150+ (varies by AnnotSV version and IMPACT preprocessing configuration)

---

## Critical Columns (Must be present)

### Structural Variant Identification

| Column Name | Type | Format | Example | Description |
|---|---|---|---|---|
| `AnnotSV_ID` | String | `samplex_chrN_start_end_SVTYPE` | `samplex_chr1_1000_5000_DEL` | Unique SV identifier (AnnotSV format) |
| `SV_chrom` | String | 1-22, X, Y, M | `chr1` or `1` | Chromosome (with or without "chr" prefix) |
| `SV_start` | Integer | 1-based genomic position | `1000` | Start position of SV |
| `SV_end` | Integer | 1-based genomic position | `5000` | End position of SV |
| `SV_length` | Integer | Length in base pairs | `4000` | Length of SV (end - start) |
| `SV_type` | String | DEL, DUP, INS, INV, TRA, BND, CNV | `DEL` | Type of structural variant |
| `Samples_ID` | String/Integer | Sample identifier | `test_sample` or `sample_001` | Sample identifier |

### IMPACT-SV Specific (Added during preprocessing)

| Column Name | Type | Values | Example | Description |
|---|---|---|---|---|
| `READ_SUPPORT_FILTERING` | String | PASS, FAIL, LowQual, etc. | `PASS` | Read support classification (IMPACT-SV filter) |

---

## AnnotSV Annotation Columns (150+ total)

### Annotation Mode & Location

| Column Name | Type | Description |
|---|---|---|
| `Annotation_mode` | String | Mode of annotation (e.g., "split", "full") |
| `CytoBand` | String | Cytogenetic band location |

### Gene Information

| Column Name | Type | Description |
|---|---|---|
| `Gene_name` | String | HGNC gene symbol |
| `Gene_count` | Integer | Number of genes completely or partially overlapped |
| `Closest_left` | String | Name of the closest gene to the left (if no gene overlapped) |
| `Closest_right` | String | Name of the closest gene to the right (if no gene overlapped) |
| `NCBI_gene_ID` | String | NCBI (Entrez) gene ID |

### Transcript Information

| Column Name | Type | Description |
|---|---|---|
| `Tx` | String | Transcript identifier |
| `Tx_version` | Float | Transcript version |
| `Tx_start` | Integer | Transcript start position |
| `Tx_end` | Integer | Transcript end position |
| `Overlapped_tx_length` | String | Length of overlapped transcript |
| `Overlapped_CDS_length` | String | Length of overlapped coding sequence |
| `Overlapped_CDS_percent` | Float | Percentage of CDS overlapped (0-100) |
| `Frameshift` | Float | Frameshift indicator |
| `Exon_count` | Integer | Number of exons |

### Splice Site & Location

| Column Name | Type | Description |
|---|---|---|
| `Location` | Float | Location within transcript (exon, intron, UTR, etc.) |
| `Location2` | Float | Secondary location |
| `Dist_nearest_SS` | Float | Distance to nearest splice site |
| `Nearest_SS_type` | Float | Type of nearest splice site |
| `Intersect_start` | Float | Intersection start |
| `Intersect_end` | Float | Intersection end |

### Regulatory & Pathogenic Gain/Loss

| Column Name | Type | Description |
|---|---|---|
| `RE_gene` | String | Regulatory element gene |
| `P_gain_phen` | String | Phenotype for pathogenic gain |
| `P_gain_hpo` | String | HPO term for pathogenic gain |
| `P_gain_source` | String | Source of pathogenic gain annotation |
| `P_gain_coord` | String | Coordinates for pathogenic gain |
| `P_loss_phen` | String | Phenotype for pathogenic loss |
| `P_loss_hpo` | String | HPO term for pathogenic loss |
| `P_loss_source` | String | Source of pathogenic loss annotation |
| `P_loss_coord` | String | Coordinates for pathogenic loss |
| `P_ins_phen` | String | Phenotype for pathogenic insertion |
| `P_ins_hpo` | String | HPO term for pathogenic insertion |
| `P_ins_source` | String | Source of pathogenic insertion annotation |
| `P_ins_coord` | String | Coordinates for pathogenic insertion |

### Phenotype Overlap (po_)

| Column Name | Type | Description |
|---|---|---|
| `po_P_gain_phen` | String | Phenotype with overlapped annotation for gain |
| `po_P_gain_hpo` | Float | HPO score for gain overlap |
| `po_P_gain_source` | String | Source of overlap annotation |
| `po_P_gain_coord` | String | Coordinates for overlap |
| `po_P_gain_percent` | String | Percentage overlap for gain |
| `po_P_loss_phen` | String | Phenotype with overlapped annotation for loss |
| `po_P_loss_hpo` | Float | HPO score for loss overlap |
| `po_P_loss_source` | String | Source of overlap annotation |
| `po_P_loss_coord` | String | Coordinates for overlap |
| `po_P_loss_percent` | String | Percentage overlap for loss |

### SNV/Indel within SV

| Column Name | Type | Description |
|---|---|---|
| `P_snvindel_nb` | Float | Number of SNVs/indels within SV |
| `P_snvindel_phen` | String | Phenotype associated with SNVs/indels |

### Benign Annotations (B_)

| Column Name | Type | Description |
|---|---|---|
| `B_gain_source` | String | Source of benign gain annotation (gnomAD, dbVar, etc.) |
| `B_gain_coord` | String | Coordinates for benign gain |
| `B_gain_AFmax` | Float | Maximum allele frequency for benign gain |
| `B_loss_source` | String | Source of benign loss annotation |
| `B_loss_coord` | String | Coordinates for benign loss |
| `B_loss_AFmax` | Float | Maximum allele frequency for benign loss |
| `B_ins_source` | String | Source of benign insertion annotation |
| `B_ins_coord` | String | Coordinates for benign insertion |
| `B_ins_AFmax` | Float | Maximum allele frequency for benign insertion |
| `B_inv_source` | String | Source of benign inversion annotation |
| `B_inv_coord` | String | Coordinates for benign inversion |
| `B_inv_AFmax` | Float | Maximum allele frequency for benign inversion |

### Phenotype Overlap for Benign (po_B_)

| Column Name | Type | Description |
|---|---|---|
| `po_B_gain_allG_source` | Float | Source for overlapped benign gain (all genes) |
| `po_B_gain_allG_coord` | Float | Coordinates for overlapped benign gain (all genes) |
| `po_B_gain_someG_source` | String | Source for overlapped benign gain (some genes) |
| `po_B_gain_someG_coord` | String | Coordinates for overlapped benign gain (some genes) |
| `po_B_loss_allG_source` | Float | Source for overlapped benign loss (all genes) |
| `po_B_loss_allG_coord` | Float | Coordinates for overlapped benign loss (all genes) |
| `po_B_loss_someG_source` | String | Source for overlapped benign loss (some genes) |
| `po_B_loss_someG_coord` | String | Coordinates for overlapped benign loss (some genes) |

### Sequence Features

| Column Name | Type | Description |
|---|---|---|
| `GC_content_left` | Float | GC content on left breakpoint (0-1) |
| `GC_content_right` | Float/String | GC content on right breakpoint |
| `Repeat_coord_left` | String | Repeat coordinates on left breakpoint |
| `Repeat_type_left` | String | Repeat type on left breakpoint |
| `Repeat_coord_right` | String | Repeat coordinates on right breakpoint |
| `Repeat_type_right` | String | Repeat type on right breakpoint |
| `Gap_left` | Float | Gap on left breakpoint |
| `Gap_right` | String | Gap on right breakpoint |
| `SegDup_left` | String | Segmental duplication on left |
| `SegDup_right` | String | Segmental duplication on right |
| `ENCODE_blacklist_left` | String | ENCODE blacklist status on left |
| `ENCODE_blacklist_characteristics_left` | String | ENCODE blacklist characteristics on left |
| `ENCODE_blacklist_right` | String | ENCODE blacklist status on right |
| `ENCODE_blacklist_characteristics_right` | String | ENCODE blacklist characteristics on right |

### Gene Constraint & Pathogenicity Scores

| Column Name | Type | Description |
|---|---|---|
| `ACMG` | Float | ACMG pathogenicity score |
| `HI` | Float | Haploinsufficiency score (0-1) |
| `TS` | Float | Triplosensitivity score (0-1) |
| `DDD_HI_percent` | Float | DDD haploinsufficiency percentile |

### Population Frequency Scores

| Column Name | Type | Description |
|---|---|---|
| `ExAC_delZ` | Float | ExAC deletion Z-score |
| `ExAC_dupZ` | Float | ExAC duplication Z-score |
| `ExAC_cnvZ` | Float | ExAC CNV Z-score |
| `ExAC_synZ` | Float | ExAC synonymous Z-score |
| `ExAC_misZ` | Float | ExAC missense Z-score |

### Disease & Gene Databases

| Column Name | Type | Description |
|---|---|---|
| `GenCC_disease` | Float | GenCC disease classification |
| `GenCC_moi` | Float | GenCC mode of inheritance |
| `GenCC_classification` | Float | GenCC gene-disease association classification |
| `GenCC_pmid` | String | GenCC PubMed ID references |
| `OMIM_ID` | String | OMIM gene ID |
| `OMIM_phenotype` | Float | OMIM phenotype association |
| `OMIM_inheritance` | Float | OMIM inheritance pattern |
| `OMIM_morbid` | String | OMIM morbid map entry |
| `OMIM_morbid_candidate` | String | OMIM morbid candidate entry |

### Gene Expression & Conservation

| Column Name | Type | Description |
|---|---|---|
| `LOEUF_bin` | Float | gnomAD LOEUF bin (loss-of-function observed/expected upper fraction) |
| `GnomAD_pLI` | Float | gnomAD probability of loss-of-function intolerance |
| `ExAC_pLI` | Float | ExAC probability of loss-of-function intolerance |

### ClinVar Annotations

| Column Name | Type | Description |
|---|---|---|
| `clnsig` | String | ClinVar clinical significance (Pathogenic, Benign, VUS, etc.) |
| `clndn` | String | ClinVar disease name |
| `clnhgvs` | String | ClinVar HGVS notation |
| `clnrevstat` | String | ClinVar review status |

### AnnotSV Ranking

| Column Name | Type | Description |
|---|---|---|
| `AnnotSV_ranking_score` | Float | AnnotSV ranking score (higher = more pathogenic) |
| `AnnotSV_ranking_criteria` | String | Criteria used for ranking |

### ACMG Classification

| Column Name | Type | Description |
|---|---|---|
| `ACMG_class` | Float | ACMG pathogenicity class (1-5, with 5 being most pathogenic) |

### Standard VCF Fields (if included)

| Column Name | Type | Description |
|---|---|---|
| `ID` | String | Variant ID from VCF |
| `REF` | String | Reference allele |
| `ALT` | String | Alternate allele |
| `QUAL` | Float | Quality score |
| `FILTER` | String | Filter status |
| `INFO` | String | VCF INFO field |
| `FORMAT` | String | VCF FORMAT specification |

### Sample Genotype Column(s)

| Column Name | Type | Format | Description |
|---|---|---|---|
| `{sample_id}` | String | 0/0, 0/1, 1/1, ./.  | Genotype for each sample (one column per sample) |

---

## Data Type Summary

| Type | Columns | Example | Notes |
|---|---|---|---|
| **String** | Gene_name, CytoBand, P_gain_phen, clnsig, etc. | `BRCA1`, `17q21`, `Pathogenic` | Text values, may contain special characters |
| **Integer** | SV_start, SV_end, SV_length, Gene_count, etc. | `1000`, `5000`, `4000`, `3` | Whole numbers (no decimal) |
| **Float** | AnnotSV_ranking_score, ExAC_delZ, pLI, etc. | `0.95`, `-2.5` | Decimal numbers |
| **Null/Missing** | Any column | `.`, empty string | Represented as "." or empty (varies by tool) |

---

## Use Cases & Column Selection

### For Pathogenicity Assessment
Critical columns:
- `AnnotSV_ranking_score`, `ACMG_class`, `AnnotSV_ranking_criteria`
- `P_gain_phen`, `P_loss_phen`, `B_gain_AFmax`, `B_loss_AFmax`
- `clnsig`, `HI`, `TS`

### For Gene Impact Analysis
Critical columns:
- `Gene_name`, `Gene_count`, `Overlapped_CDS_percent`
- `Location`, `Exon_count`, `Frameshift`
- `LOEUF_bin`, `GnomAD_pLI`, `ExAC_pLI`

### For Clinical Phenotyping
Critical columns:
- `P_gain_phen`, `P_loss_phen`, `P_gain_hpo`, `P_loss_hpo`
- `po_P_gain_phen`, `po_P_loss_phen`
- `OMIM_ID`, `OMIM_phenotype`, `GenCC_disease`

### For Quality Control
Critical columns:
- `READ_SUPPORT_FILTERING`, `QUAL` (if from VCF)
- `GC_content_left`, `GC_content_right`
- `Repeat_type_left`, `Repeat_type_right`
- `ENCODE_blacklist_left`, `ENCODE_blacklist_right`

---

## Integration with IMPACT-VIS

### Typical Workflow

1. **Load**: Read TSV with `read.delim(file, header=TRUE, sep="\t")`
2. **Validate**: Check critical columns (AnnotSV_ID, SV_chrom, SV_start, SV_end, SV_type)
3. **Filter**: Apply READ_SUPPORT_FILTERING == "PASS" (optional, user-configurable)
4. **Annotate**: Extract Gene_name, ACMG_class, AnnotSV_ranking_score for display
5. **Visualize**: Create SV categorical plot with genomic positions on x-axis, SV type on y-axis, colored by SV_type or ACMG_class
6. **Interact**: Tooltip shows Gene_name, P_gain_phen, P_loss_phen, clnsig, AnnotSV_ranking_score

### Example R Code

```r
# Load IMPACT-SV AnnotSV TSV
sv_data <- read.delim("test_sample_SV_IMPACT.tsv", header = TRUE, sep = "\t", stringsAsFactors = FALSE)

# Validate structure
stopifnot(all(c("AnnotSV_ID", "SV_chrom", "SV_start", "SV_end", "SV_type") %in% names(sv_data)))

# Filter by READ_SUPPORT_FILTERING
sv_pass <- sv_data[sv_data$READ_SUPPORT_FILTERING == "PASS", ]

# Summarize by SV type
table(sv_pass$SV_type)

# Extract genes affected
genes <- unique(sv_pass$Gene_name[!is.na(sv_pass$Gene_name)])

# Get pathogenic SVs
pathogenic <- sv_pass[!is.na(sv_pass$ACMG_class) & sv_pass$ACMG_class >= 4, ]
```

---

## Version History

- **v1.0** (Current): IMPACT-VIS AnnotSV schema with READ_SUPPORT_FILTERING
  - Based on AnnotSV output
  - Enhanced with IMPACT-SV preprocessing (READ_SUPPORT_FILTERING)
  - 150+ columns (varies by AnnotSV configuration)
