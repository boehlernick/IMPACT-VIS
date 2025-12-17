# Contributing to IMPACT-VIS

Thank you for your interest in contributing to `IMPACT-VIS`! This guide outlines how to set up your development environment, code style expectations, and the process for submitting pull requests.

## Table of Contents

1. [Code of Conduct](#code-of-conduct)
2. [Getting Started](#getting-started)
3. [Development Setup](#development-setup)
4. [Code Style](#code-style)
5. [Adding Features](#adding-features)
6. [Writing Tests](#writing-tests)
7. [Submitting a Pull Request](#submitting-a-pull-request)
8. [Rhino Architecture](#rhino-architecture)

---

## Code of Conduct

We are committed to providing a welcoming and inclusive environment for all contributors. Please see our [Code of Conduct](CODE_OF_CONDUCT.md) for details.

---

## Getting Started

### Prerequisites

- R >= 4.0
- Git
- Docker (recommended for reproducible testing)
- Basic familiarity with Shiny and the `rhino` framework

### Clone the Repository

```bash
git clone https://github.com/boehlernick/IMPACT-VIS.git
cd IMPACT-VIS
```

### Set Up Development Environment

#### Option 1: Local R + renv

```bash
R -e "install.packages('renv'); renv::restore(prompt = FALSE)"
```

Then open the project in RStudio and run the app.

#### Option 2: Docker (Recommended)

```bash
docker build -t impact-vis:latest .
docker run --rm -p 3838:3838 -v $(pwd):/srv/shiny-server impact-vis:latest
```

This mounts your local directory into the container for live development.

---

## Development Setup

### Project Structure

```
IMPACT-VIS/
├── app/                       # Rhino application root
│   ├── main.R                 # App entry point (initialize & wire modules)
│   ├── __init__.R             # Box module initialization
│   ├── logic/                 # Pure R functions (data, validation, plotting)
│   │   ├── __init__.R
│   │   ├── data_manager.R     # Load GDS/TSV/TXT files
│   │   ├── sample_loader.R    # Sample discovery & file path utilities
│   │   ├── validators.R       # Input validation framework (GDS/AnnotSV/CNV)
│   │   ├── error_handler.R    # Error/warning/success notifications
│   │   ├── plot_gds.R         # SNV scatter plots & baseline plots
│   │   ├── plot_sv.R          # SV categorical plots
│   │   ├── plot_cnv.R         # CNV segment plots
│   │   ├── plot_combine.R     # Multi-panel layout (3-row stacked)
│   │   └── variant_modal_helpers.R  # Tooltip & modal utilities
│   ├── view/                  # Shiny UI/server modules (box::use pattern)
│   │   ├── __init__.R
│   │   ├── main_panel.R       # Combined plot & variant display
│   │   ├── sample_input.R     # Sample selector & file input
│   │   ├── plot_settings.R    # Filter/view options (chr, tier, etc.)
│   │   ├── filters_ui.R       # Filter panel controls
│   │   ├── header_panel.R     # Header with title/info
│   │   ├── tooltip_ui.R       # Hover tooltip formatting
│   │   ├── variant_modal.R    # GDS variant annotation modal
│   │   ├── sv_variant_modal.R # SV variant annotation modal
│   │   ├── cnv_variant_modal.R # CNV variant annotation modal
│   │   ├── export_ui.R        # Data export/download controls
│   │   ├── react.R            # React component integration (if used)
│   │   └── __init__.R
│   ├── styles/                # SCSS & R-defined styles
│   │   ├── __init__.R
│   │   ├── layout.R           # R-defined layout & container styles
│   │   ├── variant_modal_style.R # Modal-specific styles
│   │   ├── main.scss          # Main stylesheet
│   │   └── _layout.scss       # Layout & responsive styles
│   ├── data/                  # Test data & per-sample state
│   │   ├── test_sample_SNV_IMPACT.gds      # Test GDS data
│   │   ├── test_sample_SNV_IMPACT.gds_variant_states.rds
│   │   ├── test_sample_SV_IMPACT.tsv       # Test AnnotSV data
│   │   ├── test_sample_CNV_IMPACT.txt      # Test CNV data
│   │   └── test_sample_variant_states.rds  # Test annotations
│   ├── js/                    # JavaScript/React components
│   │   ├── index.js
│   │   └── ToggleSection.jsx
│   └── static/                # Static assets
│       ├── css/
│       └── js/
├── tests/                     # Automated testing
│   ├── testthat.R             # Test runner setup
│   ├── testthat/              # Unit & integration tests
│   │   ├── test-*.R           # Individual test files
│   │   └── fixtures/          # Test fixture files
│   └── cypress/               # End-to-end tests
│       └── cypress.config.js
├── docs/                      # Documentation & Quarto website
│   ├── _quarto.yml            # Quarto config
│   ├── index.qmd              # Site homepage
│   ├── index.md               # Markdown homepage
│   ├── guides/                # Tutorial & reference guides
│   │   ├── 01-quick-start.qmd
│   │   ├── 01-quick-start.md
│   │   ├── 02-data-preparation.qmd
│   │   ├── 02-docker-deployment.md
│   │   ├── 03-interface-overview.qmd
│   │   └── 03-methods.md
│   ├── methods/               # Technical methods documentation
│   │   ├── 01-overview.qmd
│   │   ├── 02-snv-processing.qmd
│   │   ├── 03-sv-processing.qmd
│   │   ├── 04-cnv-processing.qmd
│   │   └── 05-architecture.qmd
│   ├── schemas/               # Input format specifications
│   │   ├── 01-overview.qmd
│   │   ├── 01-input-specifications.md
│   │   ├── 02-gds-format.qmd
│   │   ├── 02-gds-schema.md
│   │   ├── 03-sv-format.qmd
│   │   ├── 03-annotsv-schema.md
│   │   ├── 04-cnv-format.qmd
│   │   └── 05-test-fixtures.qmd
│   ├── reference/             # API reference documentation
│   │   ├── index.qmd
│   │   ├── data_manager.qmd
│   │   ├── validators.qmd
│   │   └── ...
│   ├── release/               # Release notes & roadmap
│   │   ├── 01-roadmap.md
│   │   ├── 02-changelog.md
│   │   ├── 03-v1-0-0-summary.md
│   │   └── 04-v1-0-0-delivery.md
│   ├── development/           # Developer documentation
│   │   └── 01-contributing.md
│   └── _site/                 # Rendered site (build artifact)
├── scripts/                   # Utility scripts
│   └── build_test_sample_fixture.R
├── renv/                      # R dependency management
│   ├── activate.R
│   ├── settings.json
│   └── library/
├── rsconnect/                 # RStudio Connect deployment config
├── .github/                   # GitHub configuration
│   ├── workflows/             # CI/CD pipelines
│   │   └── rhino-test.yml     # Lint, build, test
│   └── copilot-instructions.md
├── app.R                      # Rhino app launcher
├── rhino.yml                  # Rhino configuration
├── rhino.Rproj               # RStudio project file
├── renv.lock                  # Locked R dependencies
├── dependencies.R             # Explicit dependency list
├── config.yml                 # App configuration
├── Dockerfile                 # Docker image definition
├── .gitignore                 # Git ignore rules
├── .dockerignore               # Docker ignore rules
├── .lintr                     # Lint configuration
├── LICENSE                    # MIT License
├── README.md                  # Project overview
├── CONTRIBUTING.md            # Contribution guidelines
├── CHANGELOG.md               # Version history
├── CODE_OF_CONDUCT.md         # Community standards
└── CITATION.cff               # Citation metadata
```

### Understanding Rhino Modules

**Rhino** enforces separation between:

- **`logic/`**: Pure R functions for data processing, filtering, visualization
  - Functions should be pure (no side effects)
  - Roxygen comments for documentation
  - Example: `load_gds_data()`, `build_gds_plotly()`

- **`view/`**: Shiny UI and server modules
  - UI: `uiModule <- function(id) { ... }`
  - Server: `serverModule <- function(id) { ... }`
  - Example: `main_panel.R` handles combined plot display; `sample_input.R` manages file selection

### Hot Reload Development

When editing R files in `app/logic/` or `app/view/`, the app will reload automatically (if using `rhino` dev mode or Shiny's `shinyOptions(autoReload=TRUE)`).

For JavaScript/CSS changes, rebuild with `npm run build` (if applicable).

---

## Code Style

We follow the [Tidyverse style guide](https://style.tidyverse.org/) for R code and Rhino/box conventions.

### R Code Standards

**Naming:**
- Functions: `snake_case` (e.g., `load_gds_data`)
- Variables: `snake_case` (e.g., `variant_states`)
- Constants: `UPPER_SNAKE_CASE` (e.g., `DEFAULT_NUM_VARIANTS`)
- Classes: `PascalCase` (e.g., `GDSLoader`)

**Imports (Critical for Rhino):**
- Use only `box::use()` for imports — `library()` and `::` are forbidden
- Import external functions explicitly:
  ```r
  box::use(
    dplyr[filter, mutate, select],
    shiny[moduleServer, NS, reactive],
  )
  ```
- For packages with many functions (>8), import the namespace:
  ```r
  box::use(
    dplyr,
  )
  dplyr$filter(...)
  ```

**Documentation:**
- Use Roxygen comments (`#'`) for functions in `logic/`:
  ```r
  #' Load and filter GDS data
  #'
  #' @param gds_path Path to the GDS file
  #' @param num_variants Maximum number of variants to load
  #' @param filters List of filters to apply
  #'
  #' @return A data.frame with columns: chromosome, position, ref, alt, ...
  #'
  #' @examples
  #' \dontrun{
  #'   df <- load_gds_data("sample.gds", num_variants = 5000)
  #' }
  #'
  #' @export
  load_gds_data <- function(gds_path, num_variants = 5000, filters = list()) {
    # implementation
  }
  ```

**Formatting:**
- Max line length: 100 characters
- Indentation: 2 spaces
- Use `<-` for assignment (not `=`)
- Include spaces around operators: `x + y` (not `x+y`)

### Testing Style

- Test file naming: `test-<function>.R` (e.g., `test-load-gds.R`)
- Test structure:
  ```r
  testthat::test_that("function name does expected behavior", {
    # setup
    result <- my_function(input)
    
    # assert
    testthat::expect_equal(result, expected)
  })
  ```

---

## Adding Features

### Step 1: Plan Your Change

If adding a significant feature, open an issue first to discuss:
- What problem does it solve?
- How will it integrate with existing code?
- Any performance or security considerations?

### Step 2: Create a Feature Branch

```bash
git checkout -b feature/my-feature-name
```

Branch naming:
- `feature/` for new functionality
- `bugfix/` for bug fixes
- `docs/` for documentation updates
- `perf/` for performance improvements

### Step 3: Implement Your Feature

#### For Data Processing Logic

Add or modify files in `app/logic/`:

```r
# app/logic/my_new_processor.R

box::use(
  dplyr[filter, mutate],
)

#' Process variant data in a new way
#'
#' @param df Input data frame with variants
#' @param param1 A parameter
#'
#' @return Processed data frame
#'
#' @export
process_variants <- function(df, param1 = "default") {
  df |>
    filter(...) |>
    mutate(...)
}
```

#### For UI/Server Modules

Add or modify files in `app/view/`:

```r
# app/view/my_module.R

box::use(
  shiny[moduleServer, NS, plotOutput, renderPlot, tagList],
)

#' @export
ui <- function(id) {
  ns <- NS(id)
  tagList(
    plotOutput(ns("plot"))
  )
}

#' @export
server <- function(id, data) {
  moduleServer(id, function(input, output, session) {
    output$plot <- renderPlot({
      # plot code
    })
  })
}
```

### Step 4: Write Tests

For every new function in `logic/`, add corresponding tests in `tests/testthat/`:

```r
# tests/testthat/test-my-new-processor.R

box::use(
  app/logic/my_new_processor,
)

testthat::test_that("process_variants filters correctly", {
  input_df <- data.frame(
    variant_id = 1:3,
    impact = c("HIGH", "LOW", "MODERATE")
  )
  
  result <- my_new_processor$process_variants(input_df, param1 = "test")
  
  testthat::expect_equal(nrow(result), 1)  # Only HIGH impact
})
```

Run tests locally:

```bash
R -e "testthat::test_dir('tests/testthat')"
```

Or in Docker:

```bash
docker run --rm impact-dev:dev R -e "testthat::test_dir('tests/testthat')"
```

---

## Writing Tests

### Test Organization

- **Unit tests** (`test-*.R`): Test individual functions with known inputs/outputs
- **Integration tests** (prefix `test-integration-*.R`): Test multiple components working together
- **Fixtures** (`tests/testthat/fixtures/`): Small data files for testing (e.g., `annotsv.tsv`, `sample_cnv.txt`)

### Example Test

```r
box::use(
  app/logic/data_manager,
)

testthat::test_that("load_sv_data parses AnnotSV TSV", {
  # Arrange: load fixture
  fixture_path <- file.path("tests", "testthat", "fixtures", "annotsv.tsv")
  testthat::expect_true(file.exists(fixture_path))
  
  # Act: call function
  result <- data_manager$load_sv_data(fixture_path)
  
  # Assert: verify output
  testthat::expect_true(is.data.frame(result))
  testthat::expect_gt(nrow(result), 0)
  testthat::expect_true("AnnotSV_ID" %in% names(result))
})
```

### Test Coverage

Aim for:
- **High-priority functions**: 80%+ coverage (data loaders, filters, plot builders)
- **Helper functions**: 60%+ coverage
- **UI/server logic**: Smoke tests (basic functionality)

---

## Submitting a Pull Request

### Before Submitting

1. **Pull latest main**:
   ```bash
   git checkout main
   git pull origin main
   ```

2. **Rebase your branch**:
   ```bash
   git rebase main feature/my-feature-name
   ```

3. **Run all tests locally**:
   ```bash
   docker run --rm impact-dev:dev R -e "testthat::test_dir('tests/testthat')"
   ```

4. **Check code style** (Rhino lint):
   ```bash
   R -e "rhino::lint_r()"
   R -e "rhino::lint_js()"
   ```

### Create PR on GitHub

1. Push your branch: `git push origin feature/my-feature-name`
2. Open a PR on GitHub with:
   - **Title**: Brief description (e.g., "Add GDS genotype filtering")
   - **Description**: 
     - What problem does this solve?
     - How does it work?
     - Any breaking changes?
     - References to related issues
3. Link related issues: "Closes #123" (if applicable)

### PR Review Process

- At least one maintainer review required
- All CI checks must pass (tests in Docker)
- Code style suggestions should be addressed
- Once approved, merge with "Squash and merge" to keep history clean

---

## Rhino Architecture Reference

### Directory Structure & Conventions

| Path | Purpose | Example |
|------|---------|---------|
| `app/logic/` | Pure R functions | Data loading, filtering, plotting |
| `app/view/` | Shiny modules | UI and server logic |
| `app/main.R` | App entry point | Initializes modules, defines app structure |
| `app/js/` | JavaScript/React components | Custom UI components |
| `app/styles/` | SCSS stylesheets | Theming and layout |
| `rhino.yml` | Rhino configuration | Build settings, JS dependencies |

### Key Principles

1. **Separation of concerns**: Logic and view are separate
2. **Modularity**: Each feature is a self-contained module
3. **Testability**: Pure functions in `logic/` are easier to test
4. **Reproducibility**: Use `renv` to lock dependencies
5. **box::use only**: No `library()` or `::` calls

### Common Patterns

#### Pattern 1: Load Data, Then Visualize

```r
# logic/data_manager.R
#' @export
load_gds_data <- function(path, num_variants, filters) {
  # load and return data.frame
}

# logic/plot_gds.R
#' @export
build_gds_plotly <- function(df, selected_chr) {
  # build and return plotly object
}

# view/main_panel.R
#' @export
server <- function(id, sample_input_data, plot_settings_data) {
  moduleServer(id, function(input, output, session) {
    combined_plot <- reactive({
      gds_data <- load_gds_data(
        sample_input_data$gds_path(),
        filters = list(tier = plot_settings_data$selected_tier())
      )
      combine_plots(
        plot_gds(gds_data, plot_settings_data$selected_chr()),
        plot_sv(sample_input_data$sv_data()),
        plot_cnv(sample_input_data$cnv_data())
      )
    })
    
    output$main_plot <- renderPlotly({
      combined_plot()
    })
  })
}
```

#### Pattern 2: Filter & Persist

```r
# logic/data_manager.R
#' @export
apply_gds_filters <- function(gds_handle, filters, bravo_thresh) {
  # apply filters and return variant indices
}

# view/variant_modal.R
save_variant_annotation <- function(sample_id, variant_key, note, tags) {
  # persist to RDS
  saveRDS(annotations, get_rds_path(sample_id))
}
```

---

## Questions or Issues?

- **Bug report**: Open an issue using our [bug report template](.github/ISSUE_TEMPLATE/bug_report.md)
- **Feature request**: Open an issue using our [feature request template](.github/ISSUE_TEMPLATE/feature_request.md)
- **Questions**: Use GitHub Discussions or email maintainers

---

## License

By contributing to `IMPACT-VIS`, you agree that your contributions will be licensed under the MIT License.

Happy coding! 🎉
