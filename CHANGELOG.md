# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Changed
- Replaced the SNV/Indel and SV tabular views with compact DT tables that preserve full row context and support row selection into the existing modal workflow

### Fixed
- Restored browser coverage in CI with Cypress checks against the live app
- Hardened partial-failure sample loading and error fallback behavior for missing or invalid files
- SNV/Indel and SV table interactions now surface the Plot tab and open the correct modal entry point from the row selection path
## [1.0.0] - 2025-12-17

### Added
- Initial public release of the Rhino-based Shiny application for integrated SNV/Indel, SV, and CNV exploration
- Quarto documentation site covering quick start, data preparation, interface behavior, schemas, methods, and API reference
- Reproducible local setup via `renv`, `install.R`, and a Docker image based on `rocker/r-ver`
- Automated validation through `tests/testthat`, Rhino JS/Sass linting, and Cypress browser tests

### Changed
- Added validation-backed file loading, partial-failure tolerant sample loading, and user-facing notification helpers
- Added annotation download support and PNG plot export via the Plotly toolbar
- Added compact DT-based SNV/Indel and SV tables integrated with the existing modal workflow

### Known Limitations
- Annotation persistence is file-backed (`*.rds`) and is best suited to single-user or small-team deployments
- Multi-sample comparison workflows are not yet implemented
- Advanced filtering (logical queries) not supported (planned for v1.1.0)

## [0.1.0] - 2024-12-XX (Pre-release)

### Added
- Initial rhino-based Shiny application
- SNV/Indel visualization via GDS (SeqArray)
- Structural variant visualization (AnnotSV TSV)
- Copy number variant visualization (SCIP TXT)
- Interactive plotly-based plots with hover tooltips
- Per-sample annotation persistence (RDS-based)
- Variant filtering by tier, gene, ClinVar, genotype, BRAVO
- Sample-wise variant modal with notes and tagging

### Known Issues
- Multi-user concurrent writes to RDS not supported
- Very large GDS (> 10M variants) may require UI optimization
- Mobile UX not optimized
