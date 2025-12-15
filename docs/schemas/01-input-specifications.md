# IMPACT-VIS Input File Specifications

## GDS File Structure (IMPACT-SNV)

### Overview
IMPACT-SNV preprocessing produces chromosome-specific GDS (Genomic Data Structure) files from VCF input, annotated with IMPACT scores and variant functional annotations.

### File Naming Convention
```
{sample_id}_SNV_IMPACT.gds
Example: test_sample_SNV_IMPACT.gds
```

### Required Structure

#### Core Data Nodes (SeqArray standard)
- `chromosome` — Chromosome number (1-22, X, Y, MT)
- `position` — Variant position (1-based)
- `variant.id` — Unique variant identifier
- `allele` — Reference and alternate alleles
- `genotype` — Genotype matrix for samples
- `$dosage` — Dosage encoding (0, 1, 2)
- `$dosage_alt` — Alternate allele dosage

#### Annotation Nodes

##### `annotation/info/` (Scoring & Flags)
**IMPACT-specific scores and metadata:**
- `annotation/info/impact_score` — Numerical impact score (higher = more severe)
- `annotation/info/impact_score_calc` — Calculation method (e.g., "favorannotator v2.0")
- `annotation/info/tier` — Tier classification (1-4 or custom)
- `annotation/info/clnsig_flags` — ClinVar significance flags
- `annotation/info/rank_score` — Ranking score for prioritization

##### `annotation/info/FunctionalAnnotation/` (190+ Annotations)
**Comprehensive functional annotations (added by favorannotator):**

**Variant Information** (Core)
- `VarInfo` — Variant classification (missense, synonymous, frameshift, etc.)
- `genecode_comprehensive_info` — Gene and transcript information
- `IMPACT_Calc` — IMPACT calculation method

**ClinVar Annotations**
- `clnsig` — ClinVar clinical significance (Pathogenic, Benign, VUS, etc.)
- `clndn` — ClinVar disease name
- `clnhgvs` — ClinVar HGVS notation
- `clnrevstat` — ClinVar review status

**Population Frequency**
- `bravo_af` — Bravo allele frequency
- `gnomad_af` — gnomAD allele frequency
- `exac_af` — ExAC allele frequency
- `ukb_af` — UK Biobank allele frequency

**In Silico Predictions**
- `aloft_prediction` — ALoFT prediction (Frameshift_Variant, etc.)
- `aloft_value` — ALoFT numerical score
- `sift_prediction` — SIFT prediction
- `sift_score` — SIFT numerical score
- `polyphen_prediction` — PolyPhen prediction
- `polyphen_score` — PolyPhen numerical score
- `cadd_score` — CADD score

**Conservation & Structural**
- `phylop_score` — PhyloP conservation score
- `phastcons_score` — PhastCons conservation score
- `gerp_score` — GERP conservation score
- `splicing_related_fields` — Splice site impact annotations (50+ variants)

**Additional Fields** (Sample-specific and QC-related)
- 140+ additional annotation fields covering:
  - Regulatory region information
  - Amino acid change predictions
  - Transcript-level impacts
  - Codon changes
  - Domain annotations
  - Disease association fields

### Data Type Examples

```r
# Example: Reading variant-level annotations
chromosome <- seqGetData(gds, "chromosome")          # integer vector
position <- seqGetData(gds, "position")              # integer vector
impact_score <- seqGetData(gds, "annotation/info/impact_score")  # numeric vector
clinvar <- seqGetData(gds, "annotation/info/FunctionalAnnotation/clnsig")  # character vector
bravo_af <- seqGetData(gds, "annotation/info/FunctionalAnnotation/bravo_af")  # numeric vector
```

### Validation Checklist
- ✅ File exists and is readable
- ✅ Contains chromosome, position, variant.id nodes
- ✅ Genotype matrix available ($dosage or similar)
- ✅ At least one annotation/info node present
- ✅ Sample count > 0, variant count > 0

---

## TSV File Structure (IMPACT-SV / AnnotSV)

### Overview
Structural variant annotations in AnnotSV format, enriched with IMPACT-SV preprocessing (READ_SUPPORT_FILTERING annotation added).

### File Naming Convention
```
{sample_id}_SV_IMPACT.tsv
Example: test_sample_SV_IMPACT.tsv
```

### Required Columns (Critical)
These columns MUST be present:
- `AnnotSV_ID` — Unique SV identifier (format: `samplex_chr1_position1_position2_SVTYPE`)
- `SV_chrom` — Chromosome (1-22, X, Y, M; may include "chr" prefix)
- `SV_start` — Start position (1-based, integer)
- `SV_end` — End position (1-based, integer)
- `SV_length` — SV length in bp (integer)
- `SV_type` — Structural variant type (DEL, DUP, INS, INV, TRA, BND, CNV)
- `Samples_ID` — Sample identifier

### IMPACT-SV Specific Columns
- `READ_SUPPORT_FILTERING` — Read support classification (e.g., "PASS", "FAIL", "LowQual")
  - Values: typically "PASS" or filtering decision label
  - Applied during IMPACT-SV preprocessing
  - Optional but recommended (validation warns if missing)

### Standard AnnotSV Annotation Columns (Partial List)
- `Annotation_mode` — Annotation source mode (split, full)
- `CytoBand` — Cytogenetic band
- `Gene_name` — Gene symbol
- `Gene_count` — Count of genes overlapped
- `Tx` — Transcript identifier
- `Location` — Variant location relative to transcript
- `OverlapAnnotation_ID` — Overlapping annotation IDs
- `P_gain_phen` / `P_loss_phen` — Phenotype gain/loss annotations
- `Phenotypes` — Associated phenotypes (OMIM, HPO)
- `ACMG_class` — ACMG pathogenicity classification (1-5)
- `AnnotSV_ranking_score` — AnnotSV ranking score
- `AnnotSV_ranking_criteria` — Ranking criteria

### Sample Column Specification
AnnotSV includes per-sample genotype columns:
- `{sample_id}` — Genotype column for each sample (e.g., `test_sample`)
  - Format: "0/0", "0/1", "1/1" or "./."

### Data Type Examples

```r
# Example: Reading SV annotations
annotsv <- read.delim("sample_SV_IMPACT.tsv", stringsAsFactors = FALSE)

# Critical columns
table(annotsv$SV_type)                    # Distribution of SV types
table(annotsv$READ_SUPPORT_FILTERING)     # Read support classification
filtered <- annotsv[annotsv$READ_SUPPORT_FILTERING == "PASS", ]  # Filter

# Functional annotation
genes <- unique(annotsv$Gene_name)        # Unique genes affected
pathogenic <- annotsv[annotsv$ACMG_class >= 4, ]  # Pathogenic SVs
```

### Validation Checklist
- ✅ File is tab-delimited TSV with header
- ✅ Contains critical columns: AnnotSV_ID, SV_chrom, SV_start, SV_end, SV_type, Samples_ID
- ✅ SV_type values are valid (DEL, DUP, INS, INV, TRA, BND, CNV)
- ✅ SV_start < SV_end
- ✅ READ_SUPPORT_FILTERING present (warning if missing)
- ✅ At least 1 data row (after header)

---

## TXT File Structure (IMPACT-CNV)

### Overview
Copy number variant calls from SCIP (Somatic Copy Number alteration Calling in scRNA-seq) with IMPACT interpretation and QC filtering.

### File Naming Convention
```
{sample_id}_CNV_IMPACT.txt
Example: test_sample_CNV_IMPACT.txt
```

### Format Specification

**NO HEADER ROW** — Plain headerless tab-separated text file

**Exactly 6 Columns (in order):**

| Column # | Name | Type | Example | Description |
|----------|------|------|---------|-------------|
| 1 | cnv_identifier | string | `CNV_chr1_1000_5000_DEL` | Unique CNV identifier (e.g., `CNV_chr{chr}_{start}_{end}_{type}`) |
| 2 | sample_interval | string | `test_sample.chr1.1000.5000.DEL` | Sample-interval notation: `{sample_id}.chr{chr}.{start}.{end}.{type}` |
| 3 | interpretation | string | `Passed` or `Failed` | QC interpretation status (see below for valid values) |
| 4 | user_note | string | `High confidence, validated by FISH` | User annotation/notes (free text) |
| 5 | date_and_time | string | `2025-01-08 14:30:00` | Timestamp of QC decision (ISO 8601 format: YYYY-MM-DD HH:MM:SS) |
| 6 | username | string | `analyst_user1` | Username of person performing QC |

### Interpretation Field Values

**Standard Values** (QC Filtering):
- `Passed` — CNV passes QC (typically included in analysis)
- `Failed` — CNV fails QC (typically excluded from analysis)

**Custom Values** (Site-specific):
- Other interpretation labels may be used (e.g., "LowConfidence", "NeedManualReview")
- Validation warns if non-standard values present
- App filters to `Passed` by default (configurable)

### Column Specifications

**Column 1: cnv_identifier**
- Format: `CNV_chr{1-22|X|Y}_{start}_{end}_{DEL|DUP|...}`
- Must be unique per CNV
- Example: `CNV_chr3_50000_75000_DUP`

**Column 2: sample_interval**
- Format: `{sample_id}.chr{1-22|X|Y}.{start}.{end}.{DEL|DUP|...}`
- sample_id: numeric or alphanumeric identifier
- start/end: genomic positions (integers)
- Example: `test_sample.chr3.50000.75000.DUP`

**Column 3: interpretation**
- Required: "Passed" or "Failed"
- Case-sensitive: use exact capitalization
- Used for filtering (e.g., exclude "Failed" CNVs from visualization)

**Column 4: user_note**
- Free-text field for annotations
- May contain special characters, commas, quotes
- Can be empty (represented as "." or empty string)

**Column 5: date_and_time**
- ISO 8601 format: `YYYY-MM-DD HH:MM:SS`
- Example: `2025-01-08 14:30:00`
- May include timezone (validation tolerant)

**Column 6: username**
- Username or analyst identifier
- Example: `analyst_user1`, `john_smith`, or `system_user`

### Example File Content

```
CNV_chr1_1000_5000_DEL	test_sample.chr1.1000.5000.DEL	Passed	Validated by FISH	2025-01-01 10:00:00	analyst1
CNV_chr2_8000_12000_DUP	test_sample.chr2.8000.12000.DUP	Passed	High confidence	2025-01-01 11:00:00	analyst1
CNV_chr3_50000_75000_DEL	test_sample.chr3.50000.75000.DEL	Failed	Low confidence score	2025-01-02 09:30:00	analyst2
```

### Data Type Examples

```r
# Example: Reading CNV data
col_names <- c(
  "CNV_Identifier", "Sample_Interval", "Interpretation",
  "User_Note", "Date_Time", "Username"
)

cnv <- read.delim("sample_CNV_IMPACT.txt", col.names = col_names, header = FALSE)

# Filter to passing CNVs
passing_cnvs <- cnv[cnv$Interpretation == "Passed", ]

# Extract genomic coordinates
coords <- separate(cnv$Sample_Interval, 
                   c("sample", "chr", "start", "end", "type"), 
                   sep = "\\.")
```

### Validation Checklist
- ✅ File is plain text, tab-delimited
- ✅ NO header row
- ✅ Exactly 6 columns per row
- ✅ Column 1: valid CNV identifier format
- ✅ Column 2: valid sample_interval format
- ✅ Column 3: interpretation is "Passed" or "Failed" (warning if other)
- ✅ Column 5: valid timestamp format
- ✅ At least 1 data row
- ✅ No trailing whitespace or incomplete lines

---

## File Format Quick Reference

| File Type | Extension | Header | Columns | Key Validation | Filtering |
|-----------|-----------|--------|---------|-----------------|-----------|
| **GDS** | `.gds` | N/A (binary) | seqArray structure | Variant/sample counts, annotation nodes | — |
| **SV TSV** | `.tsv` | YES (tab-delimited) | 20+ (critical: AnnotSV_ID, SV_chrom, SV_start, SV_end, SV_type, READ_SUPPORT_FILTERING) | Column presence, SV_type valid, start < end | Optional: READ_SUPPORT_FILTERING |
| **CNV TXT** | `.txt` | NO (headerless) | Exactly 6 (cnv_id, sample_interval, interpretation, user_note, date_time, username) | 6-column format, interpretation valid | Interpretation == "Passed" |

---

## Integration with IMPACT-VIS

### Data Loading Workflow

```
1. User selects files (sample_id_SNV_IMPACT.gds, sample_id_SV_IMPACT.tsv, sample_id_CNV_IMPACT.txt)
    ↓
2. Validation layer checks format/structure
    ├─ GDS: seqArray structure + annotation nodes
    ├─ TSV: columns + READ_SUPPORT_FILTERING
    └─ TXT: 6-column format + interpretation field
    ↓
3. Load approved files into memory
    ├─ GDS: seqOpen() → apply filters → retrieve annotations
    ├─ TSV: read.delim() + optional READ_SUPPORT filtering
    └─ TXT: read.delim(header=FALSE) + interpretation filtering
    ↓
4. Render visualizations
    ├─ GDS: Interactive SNV scatter plot (IMPACT score vs. genomic position)
    ├─ TSV: SV categorical plot (SV type vs. genomic position)
    └─ TXT: CNV segment plot (CNV segments vs. genomic position)
```

### Typical Analysis Workflow

1. **Data Preparation** (user's IMPACT preprocessing)
   - IMPACT-SNV: VCF → GDS (with favorannotator annotations)
   - IMPACT-SV: VCF → AnnotSV TSV (with READ_SUPPORT_FILTERING added)
   - IMPACT-CNV: SCIP → TXT (with interpretation and date fields added)

2. **File Upload** (IMPACT-VIS)
   - User selects sample ID and directory containing files
   - App validates all three files
   - Loads available data (partial tolerance)

3. **Filtering & Exploration**
   - Apply filters (tier, gene, clinvar, bravo AF)
   - View annotations via tooltips
   - Create custom annotations (user_note in CNV, variant tags in GDS via RDS)

4. **Export & Reporting**
   - Export filtered variants to CSV
   - Generate summary statistics
   - Save session for reproducibility

---

## Troubleshooting

### "GDS validation failed: Missing annotation nodes"
- **Cause**: GDS file doesn't have annotation/info structure
- **Fix**: Re-run IMPACT-SNV preprocessing with annotator enabled

### "SV TSV missing READ_SUPPORT_FILTERING"
- **Cause**: AnnotSV TSV not processed through IMPACT-SV filtering
- **Fix**: Run IMPACT-SV preprocessing to add READ_SUPPORT_FILTERING annotation

### "CNV TXT has invalid format (expected 6 columns, found 5)"
- **Cause**: Missing or extra columns, or missing data in one field
- **Fix**: Verify CNV TXT has exactly 6 tab-separated columns per row with no header

### "Interpretation field contains non-standard values"
- **Cause**: Custom interpretation labels used (e.g., "LowConfidence" instead of "Passed/Failed")
- **Solution**: App will still load; configure filtering to include custom values if needed
