# IMPACT-VIS GDS File Schema Documentation

## Overview

This document provides detailed specification of the IMPACT-VIS GDS file format for single nucleotide variant (SNV) and indel data. The schema is based on SeqArray format enriched with IMPACT-SNV preprocessing annotations using favorannotator.

**Format**: SeqArray GDS (Genomic Data Structure)  
**File naming**: `{sample_id}_SNV_IMPACT.gds`  
**Producer**: IMPACT-SNV pipeline (VCF → seqVCF2GDS + favorannotator annotations)  
**Structure**: Binary HDF5-based SeqArray GDS file with 190+ annotation fields

---

## Core SeqArray Structure (Required)

### Variant Information

| Node Path | Data Type | Dimension | Description |
|---|---|---|---|
| `chromosome` | Integer | (n_variants) | Chromosome number (1-22, 23=X, 24=Y, 25=MT) |
| `position` | Integer | (n_variants) | 1-based genomic position |
| `variant.id` | Character/Integer | (n_variants) | Unique variant identifier (from VCF ID or auto-generated) |
| `allele` | Character | (n_variants, 2) | Reference and alternate alleles |

### Genotype Data

| Node Path | Data Type | Dimension | Description |
|---|---|---|---|
| `genotype` | Integer | (n_variants, n_samples) | Genotype matrix (0, 1, 2 = number of alt alleles) |
| `$dosage` | Integer | (n_variants, n_samples) | Dosage encoding (0, 1, 2 for ref hom, het, alt hom) |
| `$dosage_alt` | Integer | (n_variants, n_samples) | Alternate allele dosage (0, 1, 2) |

### Sample Information

| Node Path | Data Type | Dimension | Description |
|---|---|---|---|
| `sample.id` | Character | (n_samples) | Sample identifiers |
| `sample.annotation` | ... | (n_samples, ...) | Sample-level metadata (optional) |

---

## IMPACT-SNV Annotation Structure

### Level 1: `annotation/info/` (Scoring & QC)

High-level variant severity scores and QC metadata added by IMPACT-SNV preprocessing.

#### IMPACT Scoring

| Node Path | Type | Format | Example | Description |
|---|---|---|---|---|
| `annotation/info/impact_score` | Numeric | 0-100 (or -1 for missing) | `85.5` | Numerical IMPACT severity score (higher = more severe) |
| `annotation/info/impact_score_calc` | Character | Method identifier | `favorannotator_v2.0` | Calculation method/version |
| `annotation/info/tier` | Integer | 1-4 or custom | `1` | Tier classification (1=high, 4=low priority) |

#### Variant Flags & QC

| Node Path | Type | Description |
|---|---|---|
| `annotation/info/clnsig_flags` | Character | ClinVar significance flags for filtering |
| `annotation/info/rank_score` | Numeric | Ranking score for variant prioritization |
| `annotation/info/qc_pass` | Logical | QC pass/fail flag |

### Level 2: `annotation/info/FunctionalAnnotation/` (190+ Fields)

Comprehensive functional annotations added by favorannotator. This node contains the bulk of the annotation data.

#### Variant Classification (Core)

| Node Path | Type | Example | Description |
|---|---|---|---|
| `annotation/info/FunctionalAnnotation/VarInfo` | Character | `1-1234567-A-T` | FAVOR variant identifier string used as a stable per-variant key |
| `annotation/info/FunctionalAnnotation/Consequence` | Character | `missense_variant,downstream_gene_variant` | All consequences (may be pipe-separated) |
| `annotation/info/FunctionalAnnotation/IMPACT_Calc` | Character | `HIGH` | Variant impact (HIGH, MODERATE, LOW, MODIFIER) |

#### Gene & Transcript Information

| Node Path | Type | Description |
|---|---|---|
| `annotation/info/FunctionalAnnotation/genecode_comprehensive_info` | Character | Gene symbol, transcript, and annotation details |
| `annotation/info/FunctionalAnnotation/GENE` | Character | HGNC gene symbol |
| `annotation/info/FunctionalAnnotation/TRANSCRIPT_ID` | Character | Ensembl transcript ID |
| `annotation/info/FunctionalAnnotation/BIOTYPE` | Character | Transcript biotype (protein_coding, etc.) |

#### Sequence Context

| Node Path | Type | Description |
|---|---|---|
| `annotation/info/FunctionalAnnotation/SIFT_prediction` | Character | SIFT prediction (deleterious, tolerated) |
| `annotation/info/FunctionalAnnotation/SIFT_score` | Numeric | SIFT score (0-1) |
| `annotation/info/FunctionalAnnotation/PolyPhen_prediction` | Character | PolyPhen prediction (probably_damaging, possibly_damaging, benign) |
| `annotation/info/FunctionalAnnotation/PolyPhen_score` | Numeric | PolyPhen score (0-1) |
| `annotation/info/FunctionalAnnotation/CADD_score` | Numeric | CADD score (0-60+) |
| `annotation/info/FunctionalAnnotation/REVEL_score` | Numeric | REVEL score (0-1) |

#### Protein Impact (ALoFT)

| Node Path | Type | Description |
|---|---|---|
| `annotation/info/FunctionalAnnotation/aloft_prediction` | Character | ALoFT prediction (Frameshift_Variant, In_Frame_Indel, etc.) |
| `annotation/info/FunctionalAnnotation/aloft_value` | Numeric | ALoFT score |
| `annotation/info/FunctionalAnnotation/aloft_high_confidence` | Logical | High confidence flag |

#### Conservation Scores

| Node Path | Type | Description |
|---|---|---|
| `annotation/info/FunctionalAnnotation/phylop_score` | Numeric | PhyloP conservation score (-14.1 to 6.4) |
| `annotation/info/FunctionalAnnotation/phastcons_score` | Numeric | PhastCons conservation score (0-1) |
| `annotation/info/FunctionalAnnotation/gerp_score` | Numeric | GERP conservation score |

#### ClinVar Annotations

| Node Path | Type | Example | Description |
|---|---|---|---|
| `annotation/info/FunctionalAnnotation/clnsig` | Character | `Pathogenic\|Likely_pathogenic` | ClinVar clinical significance |
| `annotation/info/FunctionalAnnotation/clndn` | Character | `Breast_and_ovarian_cancer_susceptibility` | ClinVar disease name |
| `annotation/info/FunctionalAnnotation/clnhgvs` | Character | `NC_000017.11:g.41201119G>A` | ClinVar HGVS notation |
| `annotation/info/FunctionalAnnotation/clnrevstat` | Character | `criteria_provided,_multiple_submitters,_no_conflicts` | ClinVar review status |

#### Population Frequency

| Node Path | Type | Example | Description |
|---|---|---|---|
| `annotation/info/FunctionalAnnotation/bravo_af` | Numeric | `0.0001` | Bravo allele frequency (0-1) |
| `annotation/info/FunctionalAnnotation/gnomad_af` | Numeric | `0.0001` | gnomAD allele frequency |
| `annotation/info/FunctionalAnnotation/gnomad_af_popmax` | Numeric | `0.0002` | gnomAD maximum population AF |
| `annotation/info/FunctionalAnnotation/exac_af` | Numeric | `0.00012` | ExAC allele frequency |
| `annotation/info/FunctionalAnnotation/exac_af_popmax` | Numeric | `0.0002` | ExAC maximum population AF |
| `annotation/info/FunctionalAnnotation/uk_biobank_af` | Numeric | `0.00015` | UK Biobank allele frequency |

#### Splicing Predictions (50+ variants)

| Node Path (Examples) | Type | Description |
|---|---|---|
| `annotation/info/FunctionalAnnotation/MaxEntScan_alt` | Numeric | MaxEnt splice site prediction (alt) |
| `annotation/info/FunctionalAnnotation/MaxEntScan_ref` | Numeric | MaxEnt splice site prediction (ref) |
| `annotation/info/FunctionalAnnotation/SpliceAI_DS_AG` | Numeric | SpliceAI delta score (AG site) |
| `annotation/info/FunctionalAnnotation/SpliceAI_DS_AL` | Numeric | SpliceAI delta score (AL site) |
| `annotation/info/FunctionalAnnotation/SpliceAI_DS_DG` | Numeric | SpliceAI delta score (DG site) |
| `annotation/info/FunctionalAnnotation/SpliceAI_DS_DL` | Numeric | SpliceAI delta score (DL site) |
| `annotation/info/FunctionalAnnotation/SpliceAI_DP_AG` | Integer | SpliceAI distance to nearest AG site |
| ... (40+ additional splice site predictions) | ... | Detailed splice site annotations |

#### Regulatory & Structural Regions

| Node Path | Type | Description |
|---|---|---|
| `annotation/info/FunctionalAnnotation/ENCODE_TFBS` | Character | ENCODE transcription factor binding sites |
| `annotation/info/FunctionalAnnotation/ENCODE_DNase1` | Character | ENCODE DNase I hypersensitive sites |
| `annotation/info/FunctionalAnnotation/GERP_elements` | Character | GERP regulatory elements |
| `annotation/info/FunctionalAnnotation/segmental_duplication` | Logical | Presence in segmental duplication |
| `annotation/info/FunctionalAnnotation/repeat_region` | Character | Repeat element annotation |

#### Disease Association (OMIM, HPO, etc.)

| Node Path | Type | Description |
|---|---|---|
| `annotation/info/FunctionalAnnotation/OMIM_ID` | Character | OMIM gene ID |
| `annotation/info/FunctionalAnnotation/OMIM_phenotype` | Character | Associated OMIM phenotypes |
| `annotation/info/FunctionalAnnotation/OMIM_inheritance` | Character | Inheritance pattern (AD, AR, etc.) |
| `annotation/info/FunctionalAnnotation/OMIM_morbid` | Logical | OMIM morbid map gene |
| `annotation/info/FunctionalAnnotation/HPO_term` | Character | Human Phenotype Ontology terms |
| `annotation/info/FunctionalAnnotation/HPO_ID` | Character | HPO identifiers |

#### Gene Constraint Scores

| Node Path | Type | Range | Description |
|---|---|---|---|
| `annotation/info/FunctionalAnnotation/gnomad_pLI` | Numeric | 0-1 | gnomAD probability of loss-of-function intolerance |
| `annotation/info/FunctionalAnnotation/gnomad_mis_z` | Numeric | -∞ to +∞ | gnomAD missense Z-score |
| `annotation/info/FunctionalAnnotation/gnomad_syn_z` | Numeric | -∞ to +∞ | gnomAD synonymous Z-score |
| `annotation/info/FunctionalAnnotation/gnomad_oe_lof` | Numeric | 0-1+ | gnomAD observed/expected LOF ratio |
| `annotation/info/FunctionalAnnotation/gnomad_oe_mis` | Numeric | 0-1+ | gnomAD observed/expected missense ratio |
| `annotation/info/FunctionalAnnotation/exac_pLI` | Numeric | 0-1 | ExAC probability of loss-of-function intolerance |
| `annotation/info/FunctionalAnnotation/exac_mis_z` | Numeric | -∞ to +∞ | ExAC missense Z-score |
| `annotation/info/FunctionalAnnotation/ddd_hi_percent` | Numeric | 0-100 | DDD haploinsufficiency percentile |

#### Codon & Amino Acid Context

| Node Path | Type | Description |
|---|---|---|
| `annotation/info/FunctionalAnnotation/codon_position` | Integer | Position within codon (1, 2, or 3) |
| `annotation/info/FunctionalAnnotation/codon_change` | Character | Codon change annotation (XXX>YYY) |
| `annotation/info/FunctionalAnnotation/amino_acid_change` | Character | Amino acid change (p.X123Y format) |
| `annotation/info/FunctionalAnnotation/synonymous_flag` | Logical | Synonymous variant flag |

#### Additional Annotation Fields (110+ more)

The FunctionalAnnotation node contains 110+ additional fields covering:
- Domain/motif annotations (InterPro, Pfam, etc.)
- Additional pathogenicity predictors
- Regulatory element annotations
- Comparative genomics data
- Ethnic-specific allele frequencies
- Clinical interpretation flags
- Strand information
- Strand conservation
- And many more bioinformatics annotations

---

## Data Type Reference

| Type | Format | Range/Examples | Notes |
|---|---|---|---|
| **Integer** | Whole number | -∞ to +∞ | Chromosome (1-25), position, tier (1-4) |
| **Numeric/Float** | Decimal | 0-1, -14 to +6, etc. | Scores, AF, Z-scores, P-values |
| **Character** | Text string | "missense_variant", "HIGH", etc. | Gene names, predictions, classifications |
| **Logical** | Boolean | TRUE / FALSE | Flags (is_pathogenic, high_confidence, etc.) |
| **Null/Missing** | NA or -1 | Platform-dependent | Represented as NA or special values (-1, ".") |

---

## Access Patterns in IMPACT-VIS

### Reading Core Variants

```r
library(SeqArray)

gds <- seqOpen("test_sample_SNV_IMPACT.gds", readonly = TRUE)

# Get basic variant info
chr <- seqGetData(gds, "chromosome")
pos <- seqGetData(gds, "position")
var_id <- seqGetData(gds, "variant.id")

# Get samples
samples <- seqGetData(gds, "sample.id")
n_variants <- length(var_id)
n_samples <- length(samples)
```

### Reading IMPACT Scores

```r
# Get impact score and tier
impact_score <- seqGetData(gds, "annotation/info/impact_score")
tier <- seqGetData(gds, "annotation/info/tier")

# Get functional classification
var_info <- seqGetData(gds, "annotation/info/FunctionalAnnotation/VarInfo")
```

### Reading ClinVar & Frequency Data

```r
# ClinVar annotations
clnsig <- seqGetData(gds, "annotation/info/FunctionalAnnotation/clnsig")
clndn <- seqGetData(gds, "annotation/info/FunctionalAnnotation/clndn")

# Population frequencies
bravo_af <- seqGetData(gds, "annotation/info/FunctionalAnnotation/bravo_af")
gnomad_af <- seqGetData(gds, "annotation/info/FunctionalAnnotation/gnomad_af")
```

### Reading Genotypes

```r
# Get dosage for first sample
dosage <- seqGetData(gds, "$dosage")
sample_1_dosage <- dosage[1, ]  # Dosage for sample 1

# Get alt dosage for filtering
dosage_alt <- seqGetData(gds, "$dosage_alt")
het_variants <- which(dosage_alt[1, ] == 1)
homalt_variants <- which(dosage_alt[1, ] == 2)
```

### Applying Filters

```r
# Filter variants by tier
seqSetFilter(gds, variant.sel = (tier == 1))
filtered_var <- seqGetData(gds, "variant.id")

# Filter by allele frequency
seqSetFilter(gds, variant.sel = (bravo_af < 0.01 | is.na(bravo_af)))

# Clear filters
seqResetFilter(gds)

seqClose(gds)
```

---

## Integration with IMPACT-VIS

### Typical Workflow

1. **Open GDS**: `seqOpen("sample_SNV_IMPACT.gds", readonly=TRUE)`
2. **Validate**: Check core structure (chromosome, position, variant.id)
3. **Check Annotations**: Verify FunctionalAnnotation node with 190+ fields present
4. **Apply Filters**: Use seqSetFilter() for tier, ClinVar, allele frequency
5. **Extract Data**: Get impact_score, tier, VarInfo, genes for top N variants
6. **Create Plot**: Scatter plot with chromosome (x), position (y), colored by tier/impact
7. **Display Tooltips**: Show VarInfo, genes, ClinVar, bravo_af, aloft_prediction
8. **Persist State**: Save variant annotations in RDS (sample-specific state)

---

## Known Limitations

- **Binary Format**: GDS files are binary (HDF5-based); require SeqArray to read
- **Node Variability**: Exact annotation nodes depend on favorannotator version and configuration
- **Missing Values**: Some annotation fields may be NA/null for certain variants
- **Scalability**: GDS files can be large (1-10 GB+); designed for on-disk processing
- **Single Sample**: Typical IMPACT-SNV GDS is per-sample; multi-sample GDS possible but less common

---

## Version History

- **v1.0** (Current): IMPACT-SNV GDS with favorannotator 190+ annotations
  - Based on SeqArray format
  - Enhanced with favorannotator functional predictions
  - ~190 annotation fields in FunctionalAnnotation/
  - IMPACT scores and tier classification
