# IMPACT-VIS

Lightweight README for the `IMPACT-VIS` rhino-based Shiny app.

## Purpose

This repository contains a `rhino`-structured Shiny application for interactive exploration of genomic variants produced by the IMPACT preprocessing workflows. IMPACT-VIS supports visualization of:

- **SNV/Indels** (via chromosome-specific GDS files from IMPACT-SNV)
- **Structural Variants** (via AnnotSV TSV files from IMPACT-SV)
- **Copy Number Variants** (via TXT files from IMPACT-CNV)

The app features interactive plotting, variant annotation, and per-sample persistent annotation states.

## Quick Start

Requirements:
- R >= 4.0
- `renv` (see `renv.lock`)
- Bioconductor packages used in `renv.lock` (SeqArray/SeqVarTools)

Run locally (development):

```sh
# from repo root
R -e "install.packages('renv'); renv::restore(prompt = FALSE); shiny::runApp('app')"
```

Or run the app via RStudio by opening `app/main.R`.

## Data layout
- Place sample files into `app/data/` using these filename patterns:
  - GDS: `<sample>_SNV_IMPACT.gds`
  - GDS variant states: `<sample>_SNV_IMPACT.gds_variant_states.rds`
  - SV: `<sample>_SV_IMPACT.tsv` (AnnotSV-annotated TSV)
  - CNV: `<sample>_CNV_IMPACT.txt` (SCIP/other TSV-like)
- To build the bundled `test_sample` fixture from the provided source data, run
  `Rscript scripts/build_test_sample_fixture.R` (details in
  `docs/guides/test-sample-fixture.md`).

## Tests

This repository includes a `tests/testthat` scaffold with basic parser tests. Run tests with:

```sh
R -e "install.packages('testthat'); testthat::test_dir('tests/testthat')"
```

## Persistence

Per-sample annotation states are saved under `app/data/` as RDS files. This is suitable for single-user or small-team usage; for production or multi-user deployments consider migrating to an SQLite or other database-backed adapter.

See the [vignette](vignettes/quick-start.Rmd) for detailed workflow examples and performance tuning recommendations.

## Documentation

**📖 Full Documentation**: Visit the [IMPACT-VIS Documentation Site](https://boehlernick.github.io/impact-dev) for comprehensive guides, schema references, and release information.

Quick links:
- **[Quick Start Guide](docs/guides/01-quick-start.md)**: Installation and first steps
- **[Methods Documentation](docs/guides/03-methods.md)**: Publication-ready methods section (~3,000 words)
- **[Input Specifications](docs/schemas/01-input-specifications.md)**: Complete IMPACT data format guide (1,400+ lines)
- **[GDS Schema Reference](docs/schemas/02-gds-schema.md)**: GDS structure with 190+ field details
- **[AnnotSV Schema Reference](docs/schemas/03-annotsv-schema.md)**: AnnotSV format with 150+ columns
- **[Contributing Guidelines](CONTRIBUTING.md)**: Developer setup, code style, and pull request process
- **[Changelog](CHANGELOG.md)**: Version history and release notes
- **[Release Roadmap](RELEASE_ROADMAP.md)**: Planned work and milestones for v1.0.0

Also see the [Quick Start Vignette](vignettes/quick-start.Rmd) for canonical workflow examples.

## Citation

If you use IMPACT-VIS in your research, please cite it as:

**BibTeX:**
```bibtex
@software{boehler_2025_impact_vis,
  title = {IMPACT-VIS: Interactive Visualization of Genomic Variants from IMPACT Preprocessing},
  author = {Boehler, Nicholas},
  year = {2025},
  url = {https://github.com/boehlernick/IMPACT-VIS},
  version = {1.0.0}
}
```

**APA:**
Boehler, N. (2025). IMPACT-VIS: Interactive visualization of genomic variants from IMPACT preprocessing (Version 1.0.0) [Computer software]. https://github.com/boehlernick/IMPACT-VIS

See [`CITATION.cff`](CITATION.cff) for additional citation formats.

## License
This project is released under the MIT License. See `LICENSE`.

## Contributing
We welcome issues, bug reports, and pull requests. Please see [CONTRIBUTING.md](CONTRIBUTING.md) for guidelines on development setup and code style.
