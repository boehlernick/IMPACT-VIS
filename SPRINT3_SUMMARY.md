# Sprint 3 Summary: Input Validation & Error Handling

**Completed**: December 8, 2025  
**Status**: ✅ Complete (Ready for Docker validation and v1.0.0 release)

## Overview
Sprint 3 focused on ensuring IMPACT-VIS gracefully handles malformed input files instead of crashing. This is critical for publication-ready robustness: users are informed of problems clearly, and the app functions with whatever valid data is available.

## Deliverables

### 1. Validation Framework (`app/logic/validators.R`)
Comprehensive input validation for all three IMPACT data types:

- **`validate_gds_file()`**: 
  - Checks GDS file exists, is readable, and contains variant/sample data
  - Gracefully handles missing SeqArray package
  - Reports variant and sample counts

- **`validate_sv_tsv()`**: 
  - Verifies AnnotSV TSV has critical columns (AnnotSV_ID, SVTYPE, CHR, START, END)
  - Checks for IMPACT-SV specific annotation (READ_SUPPORT_FILTERING)
  - Tolerates missing optional annotations

- **`validate_cnv_txt()`**: 
  - Enforces IMPACT-CNV format: headerless, exactly 6 tab-separated columns
  - Validates interpretation field values (Passed/Failed)
  - Reports row counts and format issues

- **`log_validation()`**: 
  - Logs validation results to `app/data/IMPACT-VIS.log` for debugging

### 2. Error Handler Module (`app/logic/error_handler.R`)
User-friendly error messaging and graceful fallback logic:

- **`error_modal()` / `show_error()` / `show_warning()` / `show_success()`**: 
  - Creates and displays Shiny notifications for user feedback
  - Supports details, dismissible UI, auto-timeout on warnings

- **`load_with_fallback()`**: 
  - Wraps validation + load in single function
  - Returns success/failure status with error details
  - Enables partial data loading on failure

- **`load_all_files_with_fallback()`**: 
  - Loads GDS, SV, CNV in parallel with independent failure tolerance
  - Returns whatever loads successfully + error/warning lists
  - Critical for robustness: app continues if only GDS or CNV loads

- **`format_error_summary()`**: 
  - Converts internal error lists to human-readable text
  - Separates errors (failed loads) from warnings (tolerable issues)

### 3. Data Manager Enhancements (`app/logic/data_manager.R`)
Pre-load validation integrated into data loaders:

- **`load_gds_data()` (updated)**: 
  - Calls `validate_gds_file()` before opening GDS
  - Returns NULL with warning on validation failure
  - Prevents SeqArray exceptions from crashing the app

- **`load_sv_data()` (new)**: 
  - Validates TSV format before reading
  - Gracefully handles parse errors
  - Returns NULL on failure

- **`load_cnv_data()` (new)**: 
  - Validates CNV format, then reads with proper column naming
  - Filters to "Passed" interpretations by default (configurable)
  - Returns NULL on failure

### 4. Sample Loader Enhancements (`app/logic/sample_loader.R`)
New graceful fallback function for multi-file sample loading:

- **`load_sample_files()` (new)**: 
  - Loads GDS, SV, CNV independently
  - Returns list with: `gds`, `sv`, `cnv`, `errors`, `warnings`, `partial_failure`
  - Enables app to function with partial data (e.g., GDS only)

### 5. UI Integration (`app/view/main_panel.R`)
Error handling UI components:

- **Error notifications**: 
  - `show_error()` calls for failed GDS loads
  - Displays file path, validation message, and detailed error info
  - Prevents crashes from showing in browser console

- **Error context preservation**: 
  - Wraps `load_gds_data()` in `tryCatch()` 
  - Captures both errors and warnings
  - Continues app operation if data load fails

### 6. Comprehensive Tests
Three new test files validating Sprint 3:

- **`test-validators.R`**: 
  - GDS validation: missing files, unreadable files, SeqArray unavailable
  - Tests graceful handling of edge cases

- **`test-error-handler.R`**: 
  - Error modal structure validation
  - Error summary formatting (mixed errors/warnings)
  - Fallback loading with mock validation functions
  - Load error capture

- **`test-sprint3-integration.R`**: 
  - Integration tests for CNV format validation (6-column enforcement)
  - SV missing column detection
  - Error message formatting end-to-end

## Architecture: Graceful Failure by Design

```
User selects files
    ↓
sample_loader.load_sample_files()
    ├─→ validate_gds_file() + load_gds_data()
    │   └─→ [success] data loaded | [fail] NULL + error recorded
    │
    ├─→ validate_sv_tsv() + load_sv_data()
    │   └─→ [success] data loaded | [fail] NULL + error recorded
    │
    └─→ validate_cnv_txt() + load_cnv_data()
        └─→ [success] data loaded | [fail] NULL + error recorded

    Result: {gds: <data|NULL>, sv: <data|NULL>, cnv: <data|NULL>, 
             errors: [list], partial_failure: TRUE|FALSE}

        ↓
main_panel.gds_data() reactive
    └─→ Checks data availability
        ├─→ GDS available: Render plot
        ├─→ SV available: Render SV subplot
        └─→ CNV available: Render CNV subplot
        
    On ANY failure: show_error() notification to user
    User can still interact with successfully-loaded data
```

## Key Features

✅ **Validation Before Load**: Files are checked for format/structure before expensive parsing  
✅ **Independent Failure Tolerance**: One bad file doesn't crash others  
✅ **User-Friendly Messages**: Clear descriptions of what failed and why  
✅ **Partial Data Loading**: App continues if GDS/SV/CNV available partially  
✅ **Debug Logging**: All validation results logged to `IMPACT-VIS.log`  
✅ **SeqArray Graceful Fallback**: Detects missing package and reports clearly  
✅ **Shiny Integration**: Error modals integrated into app UI, no console errors  

## Testing Strategy

- **Unit tests** for each validator function
- **Integration tests** for error handler workflows
- **End-to-end tests** via Docker CI (automated on GitHub Actions)
- **Manual testing** via Docker build to verify UI notifications

## Known Limitations

- SeqArray package is required for GDS validation; errors if missing
- AnnotSV TSV READ_SUPPORT_FILTERING annotation is optional (warning if absent)
- CNV TXT interpretation field limited to "Passed"/"Failed" (other values trigger warning)
- Log file written to `app/data/IMPACT-VIS.log`; ensure write permissions

## Next Steps

1. **Docker validation** (in progress): Run full test suite in Docker container
2. **v1.0.0 Release** (pending): 
   - Tag release: `git tag -a v1.0.0 -m "Publication-ready release"`
   - Create GitHub release with methods documentation
   - Update CHANGELOG.md for v1.0.0
3. **Secondary features** (deferred to v1.1.0):
   - Performance benchmarking
   - SQLite persistence adapter

## Files Modified/Created

- ✅ `app/logic/validators.R` (new)
- ✅ `app/logic/error_handler.R` (new)
- ✅ `app/logic/data_manager.R` (updated: added validation + load_sv_data() + load_cnv_data())
- ✅ `app/logic/sample_loader.R` (updated: added load_sample_files())
- ✅ `app/view/main_panel.R` (updated: error UI + tryCatch in gds_data reactive)
- ✅ `tests/testthat/test-validators.R` (new)
- ✅ `tests/testthat/test-error-handler.R` (new)
- ✅ `tests/testthat/test-sprint3-integration.R` (new)

## Validation Checklist

- [ ] Docker image builds successfully
- [ ] `testthat::test_dir()` passes all tests in container
- [ ] GitHub Actions CI runs without errors
- [ ] Manual app testing: verify error notifications appear
- [ ] Manual app testing: verify partial data loading works (e.g., GDS only)
- [ ] Manual app testing: verify no console crashes on bad input
