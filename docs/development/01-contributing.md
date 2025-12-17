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

We are committed to providing a welcoming and inclusive environment for all contributors. Please review our [Code of Conduct](../../CODE_OF_CONDUCT.md) for detailed community standards.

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
├── app/
│   ├── main.R                 # App entry point
│   ├── logic/                 # Business logic (data loading, filtering, plotting)
│   │   ├── data_manager.R     # Load GDS/TSV/TXT files
│   │   ├── sample_loader.R    # Sample discovery & file path utilities
│   │   ├── validators.R       # Input validation framework
│   │   ├── error_handler.R    # Error/warning/success notifications
│   │   ├── plot_gds.R         # SNV scatter plots
│   │   ├── plot_sv.R          # SV categorical plots
│   │   ├── plot_cnv.R         # CNV segment plots
│   │   ├── plot_combine.R     # Multi-panel layout
│   │   └── variant_modal_helpers.R
│   ├── view/                  # UI modules
│   │   ├── main_panel.R       # Combined plot & variant display
│   │   ├── sample_input.R     # Sample selector
│   │   ├── plot_settings.R    # Filter/view options
│   │   ├── filters_ui.R       # Filter panel controls
│   │   ├── variant_modal.R    # SNV annotation modal
│   │   ├── sv_variant_modal.R # SV annotation modal
│   │   ├── cnv_variant_modal.R # CNV annotation modal
│   │   └── export_ui.R        # Data export controls
│   ├── data/                  # Sample data and persisted annotations
│   ├── js/                    # JavaScript/React components
│   └── styles/                # CSS/SASS
├── tests/
│   └── testthat/              # Unit tests
├── docs/                      # Documentation (Quarto website)
├── Dockerfile                 # Container image
├── renv.lock                  # Dependency lock file (commit this)
├── rhino.yml                  # Rhino configuration
└── README.md
```

### Understanding Rhino Modules

**Rhino** enforces separation between:

- **`logic/`**: Pure R functions for data processing, filtering, visualization
  - Functions should be pure (no side effects)
  - Roxygen comments for documentation
  - Example: `load_gds_data()`, `build_gds_plotly()`

- **`view/`**: Shiny UI and server modules
  - UI: `ui <- function(id) { ... }`
  - Server: `server <- function(id) { ... }`
  - Example: `variant_modal.R` handles variant annotation modal display

### Hot Reload Development

When editing R files in `app/logic/` or `app/view/`, the app will reload automatically (if using `rhino` dev mode or Shiny's `shinyOptions(autoReload=TRUE)`).

For JavaScript/CSS changes, rebuild with `npm run build` (if applicable).

---

## Code Style

We follow the [Tidyverse style guide](https://style.tidyverse.org/) for R code.

### R Code Standards

**Naming:**
- Functions: `snake_case` (e.g., `load_gds_data`)
- Variables: `snake_case` (e.g., `variant_states`)
- Constants: `UPPER_SNAKE_CASE` (e.g., `DEFAULT_NUM_VARIANTS`)
- Classes: `PascalCase` (e.g., `GDSLoader`)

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

#' Process variant data in a new way
#'
#' @param df Input data frame with variants
#' @param param1 A parameter
#'
#' @return Processed data frame
#'
#' @export
process_variants <- function(df, param1 = "default") {
  # implementation
  df %>%
    dplyr::filter(...) %>%
    dplyr::mutate(...)
}
```

Then source it in `app/main.R`:

```r
source("logic/my_new_processor.R")
```

#### For UI/Server Modules

Add or modify files in `app/view/`:

```r
# app/view/my_module.R

#' UI for my new module
my_module_UI <- function(id) {
  ns <- shiny::NS(id)
  shiny::tagList(
    shiny::plotOutput(ns("plot"))
  )
}

#' Server logic for my new module
my_module_SERVER <- function(id, data) {
  shiny::moduleServer(id, function(input, output, session) {
    output$plot <- shiny::renderPlot({
      # plot code
    })
  })
}
```

Register in `app/main.R`:

```r
my_module_SERVER("my_module_id", data = reactive_data)
```

### Step 4: Write Tests

For every new function in `logic/`, add corresponding tests in `tests/testthat/`:

```r
# tests/testthat/test-my-new-processor.R

testthat::test_that("process_variants filters correctly", {
  input_df <- data.frame(
    variant_id = 1:3,
    impact = c("HIGH", "LOW", "MODERATE")
  )
  
  result <- process_variants(input_df, param1 = "test")
  
  testthat::expect_equal(nrow(result), 1)  # Only HIGH impact
})
```

Run tests locally:

```bash
R -e "testthat::test_dir('tests/testthat')"
```

Or in Docker:

```bash
docker run --rm impact-vis:dev R -e "testthat::test_dir('tests/testthat')"
```

---

## Writing Tests

### Test Organization

- **Unit tests** (`test-*.R`): Test individual functions with known inputs/outputs
- **Integration tests** (prefix `test-integration-*.R`): Test multiple components working together
- **Fixtures** (`fixtures/`): Small data files for testing (e.g., `annotsv.tsv`, `sample_cnv.txt`)

### Example Test

```r
testthat::test_that("load_sv_data parses AnnotSV TSV", {
  # Arrange: load fixture
  fixture_path <- file.path("tests", "testthat", "fixtures", "annotsv.tsv")
  testthat::expect_true(file.exists(fixture_path))
  
  # Act: call function
  result <- load_sv_data(fixture_path)
  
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

Check coverage with:

```bash
covr::package_coverage()
```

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
  docker run --rm impact-vis:dev R -e "testthat::test_dir('tests/testthat')"
   ```

4. **Check code style**:
   ```bash
   # Use lintr for style checks
   R -e "install.packages('lintr'); lintr::lint_dir('app')"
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
| `.rhino/` | Rhino build artifacts | JS/CSS bundles |
| `rhino.yml` | Rhino configuration | Build settings, JS dependencies |

### Key Principles

1. **Separation of concerns**: Logic and view are separate
2. **Modularity**: Each feature is a self-contained module
3. **Testability**: Pure functions in `logic/` are easier to test
4. **Reproducibility**: Use `renv` to lock dependencies

### Common Patterns

#### Pattern 1: Load Data, Then Visualize

```r
# logic/data_manager.R
load_gds_data <- function(path, num_variants, filters) {
  # load and return data.frame
}

# logic/plot_gds.R
build_gds_plotly <- function(df, selected_chr) {
  # build and return plotly object
}

# view/gds_module.R
gds_SERVER <- function(id, sample_id) {
  moduleServer(id, function(input, output, session) {
    data <- reactive({
      load_gds_data(get_gds_path(sample_id()), num_variants = 5000)
    })
    
    output$plot <- renderPlotly({
      build_gds_plotly(data(), input$selected_chr)
    })
  })
}
```

#### Pattern 2: Filter & Persist

```r
# logic/data_manager.R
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

- **Bug report**: Open an issue with steps to reproduce
- **Feature request**: Open an issue with use case and proposed solution
- **Questions**: Discussions or email maintainers

---

## License

By contributing to `IMPACT-VIS`, you agree that your contributions will be licensed under the MIT License.

Happy coding! 🎉
