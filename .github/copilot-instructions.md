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

Three plotting modules in `app/logic/` generate subplots (ggplot2-based) for the combined visualization:
- `plot_gds.R` — SNV/indel scatter plots with IMPACT score on y-axis and genomic position on x-axis (genome-wide or single-chromosome views) → `plotly` via `ggplotly()`
- `plot_sv.R` — Structural variant plots with SV type on y-axis (categorical: Deletion, Duplication, Insertion, Inversion, Translocation) and genomic position on x-axis
- `plot_cnv.R` — Copy number variant plots with CNV segments plotted on y-axis and genomic position on x-axis
- `plot_combine.R` — Combines all three subplots into a single multi-panel visualization (3 rows stacked) with shared x-axis and optional chromosome boundary lines

All subplots return `plotly` objects for interactive tooltips. The combined plot is rendered reactively in `app/view/main_panel.R`.

## UI Framework & Styling

- **Framework**: `shiny.fluent` (Microsoft Fluent UI). Do NOT mix in base Shiny components.
- **Layout**: `app/styles/layout.R` exports container styles (`main_container_style`, `sidebar_style`, etc.)
- **SCSS**: `app/styles/main.scss` + `_layout.scss` for custom theming
- **Config**: `config.yml` sets `default_sample_dir` and log level (via `config::get()`)

## Reactive Patterns & Error Handling

**Reactive composition** (see `app/main.R` and `app/view/main_panel.R`):
- Modules return reactive lists/objects: `sample_input_data <- sample_input$server("sample_input")`
- Pass reactive objects downstream: `plot_settings_data <- plot_settings$server("plot_settings", sample_input_data)`
- Access reactive values in downstream modules with `()`: `sample_input_data$gds_path()`
- Use `reactive()` for computed values, `reactiveVal()` for mutable state

**Error handling**: `app/logic/error_handler.R` exports:
- `show_error(session, title, message)` — displays error notifications
- `show_warning(session, title, message)` — warning notifications
- `show_success(session, title, message)` — success notifications
- All use `shiny::showNotification()` internally

**Modal dialogs** (`app/view/variant_modal.R`, `sv_variant_modal.R`, `cnv_variant_modal.R`):
- Follow same module pattern (export `ui()` and `server()`)
- Accept `sample_id` and `data_dir` as reactive arguments
- Persist user annotations to RDS files (see **Persistence** section below)

## Development & Testing

**Setup**:
- `renv::restore(prompt = FALSE)` to install dependencies
- Local dev: `R -e "shiny::runApp('app')"` or open `app/main.R` in RStudio → Run App
- Docker: `docker build -t impact-vis .` then `docker run -p 3838:3838 impact-vis`

**Testing**:
- Tests in `tests/testthat/` (e.g., `test-load-gds.R`, `test-validators.R`)
- Run all tests: `R -e "testthat::test_dir('tests/testthat')"`
- Run single test file: `R -e "testthat::test_file('tests/testthat/test-load-gds.R')"`
- CI/CD: GitHub Actions workflow in `.github/workflows/rhino-test.yml`:
  - Runs on push to `main` and all PRs
  - Lint R/JS/Sass → Build JS/Sass → Unit tests (R) → E2E tests (Cypress)
  - Must pass all checks before merging
- Fixtures: `tests/testthat/fixtures/` contains sample AnnotSV TSV and CNV TXT files

**Local CLI tasks** (from repo root):
- Lint R code: `Rscript -e "rhino::lint_r()"`
- Lint JS: `Rscript -e "rhino::lint_js()"`
- Build JS assets: `Rscript -e "rhino::build_js()"`
- Build Sass: `Rscript -e "rhino::build_sass()"`

**Deployment**:
- Docker build includes `renv::restore()` and runs the app on port 3838
- Quarto docs built and published via `.github/workflows/publish-quarto.yml`

## Important Caveats

1. **File size limits**: `options(shiny.maxRequestSize = 100 * 1024 ^ 2)` in `app/main.R` — large uploads require increasing this and adjusting Docker memory.
2. **Persistence**: RDS files in `app/data/` store per-sample annotation states (suitable for single/small-team usage; production should migrate to SQLite).
3. **renv**: Never edit `renv/activate.R` or renv internals directly. Use `dependencies.R` to surface packages for packrat/rsconnect.

## Persistence & State Management

**RDS-based persistence** (`app/view/variant_modal.R`):
- Per-sample annotations stored as `<sample>_variant_states.rds` in the data directory
- Pattern: `load_states()` reads RDS, `save_states(states)` writes back on classification changes
- Suitable for single/small-team use; production deployments should migrate to SQLite

**GDS handle lifecycle** (`app/logic/sample_loader.R`):
- Always use `on.exit(seqClose(gds), add = TRUE)` immediately after `seqOpen()`
- Export `close_gds_handle()` utility for safe cleanup in edge cases
- Filters are applied to the handle in-memory, not loaded data (critical for large files)

## JavaScript & React Integration

- Custom React components in `app/js/` (e.g., `ToggleSection.jsx`)
- Import via `shiny.react[reactOutput, renderReact]` in server modules
- Use `shiny.react` to render React components in Shiny outputs

## Importing and exporting
Use only box::use for imports. Using library and :: is forbidden.

box::use statement (if needed) should be located at the top of the file.

There can be two box::use statements per file. First one should include only R packages, second should only import other scripts.

Imports in box::use should be sorted alphabetically.

**Using `[...]` syntax**: Use `[...]` to explicitly list multiple functions from a package (e.g., `shiny[NS, moduleServer, reactive]`). Do NOT use `...` as a catchall; always be explicit about what you import.

All external functions in a script should be imported. This includes operators, like `%>%`.

A script should only import functions that it uses.

## Ways of importing
There are two ways a package or a script can be imported:

**List imported functions** — Use when importing ≤ 8 functions:
```r
box::use(
  dplyr[filter, select],
  shiny[reactive, observe]
)
filter(mtcars, cyl > 4)
```

**Import package namespace** — Use when importing > 8 functions or for clarity:
```r
box::use(
  dplyr,
  shiny.fluent
)
dplyr$filter(mtcars, cyl > 4)
sf$Stack(...)
```

When moving functions to a different script:
1. Add imports for all required functions to the new file.
2. Adjust import style (direct vs. `$`) as needed.
3. Remove redundant imports from the original file.
4. Add import of the moved function in the original file (if other code depends on it).

## Exporting
If a function is used only inside a script, it should not be exported.

If a function is used by other scripts, it should be exported by adding #' @export before the function.

## Rhino modules
When creating a new module in app/view, use the template:

box::use(
  shiny[moduleServer, NS]
)

#' @export
ui <- function(id) {
  ns <- NS(id)

}

#' @export
server <- function(id) {
  moduleServer(id, function(input, output, session) {

  })
}

## Unit tests
All R unit tests are located in tests/testthat.

There should be only one test file per script, named test-{script name}.R.

If testing private functions (ones that are not exported), use this pattern:

box::use(app/logic/mymod)

impl <- attr(mymod, "namespace")

test_that('{test description}', {
    expect_true(impl$this_works())
})

## Testing exported and non-exported functions
When testing a box module that contains both exported and non-exported functions:

Import the entire module without specifying individual functions:
box::use(
  app/logic/mymodule,
)
Access exported functions using the module name with $:
test_that("exported function works", {
  expect_equal(mymodule$exported_function(1), 2)
})
For testing non-exported functions, get the module’s namespace at the start of the test file:
impl <- attr(mymodule, "namespace")

test_that("non-exported function works", {
  expect_equal(impl$internal_function(1), 2)
})
This pattern allows testing both public and private functions while maintaining proper encapsulation.

## Code style
The maximum line length is 100 characters.

## Reference Files

- **Documentation**: `docs/` (schemas, guides), `CONTRIBUTING.md`