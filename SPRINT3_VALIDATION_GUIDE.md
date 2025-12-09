# Sprint 3: Graceful Error Handling & Input Validation

## Quick Start: Using the Validation Framework

### For App Developers

If you're adding new data type support or improving robustness, use the validation framework:

```r
# In your data loader module:
box::use(app/logic/validators[validate_gds_file, validate_sv_tsv, validate_cnv_txt])

load_my_data <- function(file_path) {
  # Always validate before loading
  validation <- validate_gds_file(file_path)
  if (!validation$is_valid) {
    warning("Validation failed: ", validation$message)
    return(NULL)
  }
  
  # Now it's safe to load
  # ...
}
```

### For UI Developers

Add error notifications to user-facing functions:

```r
# In your view/controller module:
box::use(app/logic/error_handler[show_error, show_warning])

observeEvent(input$load_button, {
  tryCatch({
    # Attempt to load data
    data <- data_manager$load_gds_data(file_path)
  }, error = function(e) {
    show_error(session, 
      title = "Data Load Failed",
      message = "Unable to load SNV data.",
      details = e$message
    )
  })
})
```

## Module Reference

### `app/logic/validators.R`

**Purpose**: Validate input files before expensive parsing operations  
**Usage**: Import with `box::use(app/logic/validators[...])`

#### Functions

| Function | Input | Output | Purpose |
|----------|-------|--------|---------|
| `validate_gds_file(gds_path)` | Path to `.gds` file | `list(is_valid, message)` | Check GDS structure, variant/sample counts, SeqArray availability |
| `validate_sv_tsv(tsv_path)` | Path to AnnotSV TSV | `list(is_valid, message)` | Check critical AnnotSV columns (AnnotSV_ID, SVTYPE, CHR, START, END, READ_SUPPORT_FILTERING) |
| `validate_cnv_txt(txt_path)` | Path to CNV TXT | `list(is_valid, message)` | Enforce 6-column headerless format, check interpretation field |
| `log_validation(...)` | Sample ID, file type, path, result | NULL | Write validation log entry to `app/data/IMPACT-VIS.log` |

#### Examples

```r
# GDS validation
result <- validate_gds_file("sample_chr1_SNV_IMPACT.gds")
if (result$is_valid) {
  cat("GDS valid:", result$message)
} else {
  warning("GDS load failed:", result$message)
}

# SV validation
result <- validate_sv_tsv("sample_SV_IMPACT.tsv")
# Message may include: "SV TSV missing READ_SUPPORT_FILTERING annotation (IMPACT-SV specific)"

# CNV validation
result <- validate_cnv_txt("sample_CNV_IMPACT.txt")
# Enforces: 1. No header, 2. Exactly 6 columns per row, 3. Valid interpretation values
```

### `app/logic/error_handler.R`

**Purpose**: Display errors to users and manage graceful fallback loading  
**Usage**: Import with `box::use(app/logic/error_handler[...])`

#### Notification Functions

| Function | Params | Behavior |
|----------|--------|----------|
| `show_error(session, title, message, details)` | Shiny session + error info | Display error notification (persistent, dismiss button) |
| `show_warning(session, title, message)` | Shiny session + warning info | Display warning notification (auto-timeout 10s) |
| `show_success(session, title, message)` | Shiny session + success info | Display success notification (auto-timeout 5s) |

#### Loading Functions

| Function | Input | Output | Purpose |
|----------|-------|--------|---------|
| `load_with_fallback(path, type, validator_fn, load_fn, fallback_val)` | File details + functions | `list(success, data, error, type)` | Wraps validate + load with fallback on failure |
| `load_all_files_with_fallback(gds, sv, cnv, load_fns)` | Paths + load functions | `list(gds, sv, cnv, errors, warnings, partial_load)` | Load multiple files independently, return whatever succeeds |
| `format_error_summary(errors, warnings)` | Error/warning lists | String | Convert to human-readable format |

#### Examples

```r
# Show error to user
show_error(session,
  "File Upload Failed",
  "The SNV file is malformed.",
  "Expected 6 columns, found 3"
)

# Load with fallback
result <- load_with_fallback(
  file_path = "sample.gds",
  file_type = "GDS",
  validation_fn = validate_gds_file,
  load_fn = function(p) SeqArray::seqOpen(p),
  fallback_value = NULL
)

if (result$success) {
  show_success(session, "Loaded", "SNV data ready")
} else {
  show_error(session, "Load Failed", result$error)
}

# Load multiple files with partial tolerance
result <- load_all_files_with_fallback(
  gds_path = "sample_chr1.gds",
  sv_path = "sample_SV.tsv",
  cnv_path = "sample_CNV.txt"
)

if (length(result$errors) > 0) {
  show_warning(session, "Partial Load", format_error_summary(errors = result$errors))
}
```

### `app/logic/data_manager.R` (Updated)

**New Functions**

| Function | Input | Output | Notes |
|----------|-------|--------|-------|
| `load_gds_data()` | Path, filters, limits | Data.frame OR NULL | Now includes pre-load validation; returns NULL on failure |
| `load_sv_data(sv_path)` | Path to TSV | Data.frame OR NULL | Validates AnnotSV format before reading |
| `load_cnv_data(cnv_path, include_failed)` | Path, interpretation filter | Data.frame OR NULL | Validates IMPACT-CNV format, filters by interpretation |

**Breaking Changes**: None. Existing `load_gds_data()` signature unchanged; validation is transparent.

### `app/logic/sample_loader.R` (Updated)

**New Function**: `load_sample_files(sample_id, directory)`

Returns a list with:
```r
list(
  gds = <data.frame or NULL>,
  sv = <data.frame or NULL>,
  cnv = <data.frame or NULL>,
  errors = <character vector of error messages>,
  warnings = <character vector of warnings>,
  any_data_loaded = <logical>,
  partial_failure = <logical>
)
```

**Purpose**: Load all three data types for a sample with independent failure tolerance. The app continues operation with whatever data loads successfully.

---

## Design Principles

### 1. **Fail Early, Report Clearly**
- Validation occurs before expensive file I/O
- Error messages describe *what* failed and *why*
- Example: "CNV TXT format error: expected 6 tab-separated columns, found 3"

### 2. **Graceful Partial Failure**
- One bad file type doesn't prevent others from loading
- App shows plots/tables for available data
- Users are informed of missing data via warnings, not crashes

### 3. **User-Centric Feedback**
- Error modals, not console logs
- Dismissible notifications with clear language
- File paths and specific issues included

### 4. **Developer Debugging**
- All validation results logged to `app/data/IMPACT-VIS.log`
- Timestamp, sample ID, file type, result in each log entry
- Helps diagnose data format issues

---

## Troubleshooting

### "GDS validation failed: SeqArray package not installed"

**Issue**: SeqArray is not available in the environment.  
**Solution**: Install SeqArray via BiocManager:
```r
BiocManager::install("SeqArray")
```

### "SV TSV missing READ_SUPPORT_FILTERING annotation"

**Issue**: AnnotSV TSV doesn't have the READ_SUPPORT_FILTERING column.  
**Solution**: This is a warning, not an error. The file will still load. If you're using IMPACT-SV preprocessing, ensure READ_SUPPORT_FILTERING filtering is applied before export.

### "CNV TXT format error: expected 6 tab-separated columns"

**Issue**: CNV TXT file doesn't match IMPACT-CNV format.  
**Solution**: 
1. Ensure no header row
2. Verify exactly 6 tab-separated columns per row
3. Check for trailing whitespace or line breaks
4. Use format: `cnv_id | sample.chr.start.end.type | interpretation | note | date_time | username`

### App crashes on bad file, no error notification

**Issue**: Error handling may not be integrated in your data loader.  
**Solution**: Wrap data loading in `tryCatch()` and call `show_error()` as shown in examples above.

---

## Testing

### Unit Tests

```bash
# Run validator tests
R -e "testthat::test_file('tests/testthat/test-validators.R')"

# Run error handler tests
R -e "testthat::test_file('tests/testthat/test-error-handler.R')"

# Run integration tests
R -e "testthat::test_file('tests/testthat/test-sprint3-integration.R')"
```

### Docker Validation

```bash
docker build -t impact-vis:latest .
docker run --rm impact-vis:latest R -e "testthat::test_dir('tests/testthat')"
```

---

## Future Enhancements (v1.1.0+)

- [ ] SQLite persistence adapter for annotations
- [ ] Performance benchmarking suite
- [ ] Extended validation rules (e.g., min variant counts)
- [ ] Custom validation hooks for downstream modules
