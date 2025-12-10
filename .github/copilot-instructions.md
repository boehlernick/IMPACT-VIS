<!-- GitHub Copilot / AI agent instructions for IMPACT-VIS -->

# Quick Orientation for AI Coding Agents: IMPACT-VIS

This repository is a Rhino-structured R Shiny application for visualizing IMPACT genomic outputs. It follows Appsilon rhinoverse conventions with modular architecture, on-disk data processing, and fluent UI styling.

## Architecture & Entrypoints

- **Do NOT change** `app.R` (calls `rhino::app()`). All code goes in `app/`:
  - `app/main.R` — top-level UI/server composition & module wiring
  - `app/view/` — UI modules (each exports `ui()` and `server()`)
  - `app/logic/` — data loaders, processing, error handling, plotting helpers
  - `app/styles/` — layout styles and theme tokens
- **Module composition pattern**: Each module in `app/view/` (e.g., `sample_input.R`, `plot_settings.R`) exports `ui(id)` and `server(id, ...)`. In `app/main.R`, modules are instantiated as `api <- module$server(ns(...), deps)` and APIs are passed to downstream modules. Example:
  ```r
  sample_input_data <- sample_input$server("sample_input")  # returns reactive list
  plot_settings_data <- plot_settings$server("plot_settings", sample_input_data)  # depends on above
  ```

## Data Flow & Loaders

**Canonical data loaders** in `app/logic/data_manager.R`:
- `load_gds_data(gds_path, num_variants, filters, bravo_thresh)` — SeqArray-based, on-disk filtering, returns `data.frame` or `NULL`
- `load_sv_data(sv_path)` — AnnotSV TSV parser with validation
- `load_cnv_data(cnv_path)` — SCIP-format TXT parser

All loaders:
- Use `app/logic/validators` (e.g., `validate_gds_file()`, `validate_sv_tsv()`)
- Return `NULL` with `warning()` on validation failure (contract observed throughout)
- Call helpers in `app/logic/sample_loader.R` for file discovery (e.g., `get_sample_names()`, `expected_sample_paths()`)

**Expected file naming** in `app/data/<sample>/`:
- SNV: `<sample>_SNV_IMPACT.gds` + `<sample>_SNV_IMPACT.gds_variant_states.rds`
- SV: `<sample>_SV_IMPACT.tsv`
- CNV: `<sample>_CNV_IMPACT.txt`

## Memory & Large Files

**GDS on-disk processing pattern** (see `load_gds_data()`):
```r
gds <- seqOpen(path, allow.duplicate = TRUE)
on.exit(seqClose(gds), add = TRUE)  # Always close on exit
seqSetFilter(gds, ...)  # Filter on handle (not loaded in memory)
apply_gds_filters(gds, filters=list(...), bravo_thresh=...)  # Custom filter logic
```
- Prefer incremental reads via `seqGetData(gds, ...)` over loading entire GDS into RAM
- Rankings & subsetting happen after filtering to minimize in-memory operations

## Plotting & Visualization

Three plotting modules in `app/logic/`:
- `plot_gds.R` — ggplot2-based SNV/variant scatter/manhattan plots → `plotly` via `ggplotly()`
- `plot_sv.R` — SV circus/arc plots with customizable styling
- `plot_cnv.R` — Copy number segment plots
- `plot_combine.R` — Multi-panel layout helper

All return `plotly` objects for interactive tooltips. Reactive rendering is handled in `app/view/main_panel.R`.

## UI Framework & Styling

- **Framework**: `shiny.fluent` (Microsoft Fluent UI). Do NOT mix in base Shiny components.
- **Layout**: `app/styles/layout.R` exports container styles (`main_container_style`, `sidebar_style`, etc.)
- **SCSS**: `app/styles/main.scss` + `_layout.scss` for custom theming
- **Config**: `config.yml` sets `default_sample_dir` and log level (via `config::get()`)

## Reactive Patterns & Error Handling

- **Error handling**: `app/logic/error_handler.R` exports `show_error()`, `show_warning()`, `show_success()` for consistent notifications
- **Reactive components**: Use `reactive()`, `reactiveVal()`, `observe()`, `observeEvent()` as needed; pass reactive objects as function arguments (they auto-unwrap)
- **Modal dialogs**: `app/view/variant_modal.R`, `sv_variant_modal.R`, `cnv_variant_modal.R` follow same module pattern; pass `sample_id` reactive and `data_dir` reactive

## Development & Testing

**Setup**:
- `renv::restore(prompt = FALSE)` to install dependencies
- Local dev: `R -e "shiny::runApp('app')"` or open `app/main.R` in RStudio → Run App
- Docker: `docker build -t impact-vis .` then `docker run -p 3838:3838 impact-vis`

**Testing**:
- Tests in `tests/testthat/` (e.g., `test-load-gds.R`, `test-validators.R`)
- Run: `R -e "testthat::test_dir('tests/testthat')"`
- CI/CD: GitHub Actions workflow in `.github/workflows/rhino-test.yml` runs linting, build, and tests on push to `main` and PRs
- Fixtures: `tests/testthat/fixtures/` contains sample AnnotSV TSV and CNV TXT files

## Important Caveats

1. **File size limits**: `options(shiny.maxRequestSize = 100 * 1024 ^ 2)` in `app/main.R` — large uploads require increasing this and adjusting Docker memory.
2. **Persistence**: RDS files in `app/data/` store per-sample annotation states (suitable for single/small-team usage; production should migrate to SQLite).
3. **renv**: Never edit `renv/activate.R` or renv internals directly. Use `dependencies.R` to surface packages for packrat/rsconnect.
4. **CNV branch context**: Currently on `CNV-Plotting` branch; CNV visualization work is in progress.

## Reference Files

- **Documentation**: `docs/` (schemas, guides), `vignettes/quick-start.Rmd`, `CONTRIBUTING.md`
- **Key modules** exemplifying patterns: `sample_input.R` (data selection), `plot_settings.R` (reactive UI), `error_handler.R` (error patterns)
