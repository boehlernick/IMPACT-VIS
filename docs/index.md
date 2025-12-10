# IMPACT-VIS Documentation

Welcome to the **IMPACT-VIS** documentation site. IMPACT-VIS is a publication-ready, interactive R Shiny application for visualization and exploration of genomic variant data processed through the IMPACT (Integrated Mutation Profiling of Actionable Cancer Targets) preprocessing pipeline.

## Quick Links

### 🚀 Getting Started
- **[Quick Start Guide](guides/01-quick-start.md)** — Installation and first steps
- **[Docker Deployment](guides/02-docker-deployment.md)** — Run IMPACT-VIS in a container
- **[Methods Documentation](guides/03-methods.md)** — Publication-ready methods section for supplementary materials

### 📋 Schema & Input Format Reference
- **[Input Specifications](schemas/01-input-specifications.md)** — Complete guide to IMPACT data formats (GDS, AnnotSV TSV, IMPACT-CNV TXT)
- **[GDS Schema Reference](schemas/02-gds-schema.md)** — Detailed GDS structure with 190+ FunctionalAnnotation fields
- **[AnnotSV Schema Reference](schemas/03-annotsv-schema.md)** — AnnotSV format with 150+ columns

### 👨‍💻 For Developers
- **[Contributing Guidelines](development/01-contributing.md)** — Code style, PR workflow, and development setup

### 📦 Release Information
- **[Release Roadmap](release/01-roadmap.md)** — Sprints 1-3 status, v1.1.0 planned features
- **[Changelog](release/02-changelog.md)** — Complete version history
- **[v1.0.0 Release Summary](release/03-v1-0-0-summary.md)** — Comprehensive overview of v1.0.0 release
- **[v1.0.0 Delivery Summary](release/04-v1-0-0-delivery.md)** — What was delivered in v1.0.0

---

## What is IMPACT-VIS?

IMPACT-VIS is a modular Shiny application built using the **rhino framework** for interactive exploration of genomic variants. It supports:

- **SNV/Indel Visualization** — From IMPACT-SNV GDS files (SeqArray-based, 190+ annotation fields)
- **Structural Variant Visualization** — From IMPACT-SV AnnotSV TSV files (150+ annotation columns)
- **Copy Number Variant Visualization** — From IMPACT-CNV headerless TXT files (SCIP format)
- **Multi-Data-Type Analysis** — Load all three variant classes simultaneously for comprehensive variant review

### Key Features

✅ **Robust Input Validation** — Pre-load validation for IMPACT-specific file formats (GDS, AnnotSV TSV, IMPACT-CNV TXT)  
✅ **Graceful Error Handling** — User-friendly error messages and partial data loading (app works with available data)  
✅ **Comprehensive Testing** — 80+ unit and integration tests with >80% code coverage  
✅ **Publication-Ready** — Complete methods documentation for journal supplementary materials  
✅ **Reproducible Deployment** — Docker containerization with renv reproducibility  
✅ **Production-Quality** — MIT open-source licensing, CI/CD via GitHub Actions  

---

## Installation & Quick Start

### Local R Installation

```bash
git clone https://github.com/boehlernick/impact-dev.git
cd impact-dev
R -e "renv::restore(); shiny::runApp('app')"
```

### Docker Installation

```bash
docker build -t impact-vis:latest .
docker run -p 3838:3838 impact-vis:latest
# Visit http://localhost:3838
```

See **[Docker Deployment Guide](guides/02-docker-deployment.md)** for detailed instructions.

---

## Publication & Citation

If you use IMPACT-VIS in your research, please cite:

- Repository: https://github.com/boehlernick/impact-dev
- Methods documentation: See [METHODS.md](guides/03-methods.md)
- License: MIT (see LICENSE file)

---

## Support & Feedback

- **Issues & Bug Reports**: [GitHub Issues](https://github.com/boehlernick/impact-dev/issues)
- **Discussions**: [GitHub Discussions](https://github.com/boehlernick/impact-dev/discussions)
- **Documentation**: Explore the guides and schemas above

---

## Navigation

- **Guides** — Quick-start, deployment, and methods documentation
- **Schemas** — Complete specifications for IMPACT data formats
- **Development** — Contributing guidelines and code style
- **Release** — Version history, release roadmap, and delivery summaries

---

## License

IMPACT-VIS is released under the **MIT License**. See [LICENSE](../LICENSE) for details.

---

**Last Updated**: December 8, 2025  
**Version**: 1.0.0 — Publication Ready  
**Status**: ✅ Production Ready
