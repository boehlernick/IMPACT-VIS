# Quick Start Guide

Get IMPACT-VIS up and running in minutes.

> **Note**: IMPACT-VIS is the visualization component of the IMPACT (Integrated Mapping of Phenotype-Associated Candidate Targets) pipeline. It visualizes outputs from upstream modules:
> - **[IMPACT-SNV](https://github.com/boehlernick/IMPACT-SNV)**: SNV VCF → annotated GDS files
> - **[IMPACT-SV](https://github.com/boehlernick/IMPACT-SV)**: SV VCF → AnnotSV TSV files
> - **[IMPACT-CNV](https://github.com/boehlernick/IMPACT-CNV)**: CNV VCF → SCIP TXT files

## Prerequisites

- R >= 4.0
- git
- System libs (Debian/Ubuntu/WSL): build-essential, pkg-config, cmake, libnlopt-dev, libcurl4-openssl-dev, libssl-dev
- (Optional) Docker

## Installation

### Option 1: Local R (Development)

```bash
# Clone repository
git clone https://github.com/boehlernick/IMPACT-VIS.git
cd IMPACT-VIS

# Install renv and restore dependencies
R -e "install.packages('renv'); renv::restore(prompt = FALSE)"

# Run app
R -e "shiny::runApp()"
```

Open the URL printed in the console (e.g., **http://127.0.0.1:xxxx**).

### RStudio workflow

1. Open the `IMPACT-VIS` directory as a project in RStudio.
2. In the RStudio Console, run:
    ```r
    install.packages("renv")
    renv::restore(prompt = FALSE)
    shiny::runApp()
    ```
    (or click **Run App** in the toolbar).
3. Use the URL shown in the Console to open the app.

### Option 2: Docker (Production)

```bash
# Build image
docker build -t impact-vis:latest .

# Run container
docker run -p 3838:3838 impact-vis:latest
```

Access at **http://localhost:3838**.

See [Docker Deployment Guide](02-docker-deployment.md) for detailed options.

---

## Data Layout

Place IMPACT files in `app/data/` with these naming conventions:

| Variant Type | File Pattern | Format |
|--------------|--------------|--------|
| SNV/Indels | `<sample>_SNV_IMPACT.gds` | GDS (SeqArray) |
| SNV Variant States | `<sample>_SNV_IMPACT.gds_variant_states.rds` | RDS |
| Structural Variants | `<sample>_SV_IMPACT.tsv` | AnnotSV TSV |
| Copy Number Variants | `<sample>_CNV_IMPACT.txt` | IMPACT-CNV TXT |

Example:

```
app/data/
├── sample_1_SNV_IMPACT.gds
├── sample_1_SNV_IMPACT.gds_variant_states.rds
├── sample_1_SV_IMPACT.tsv
└── sample_1_CNV_IMPACT.txt
```

For test data format specifications, see [Input Specifications](../schemas/01-input-specifications.md).

---

## First Steps

1. **Start the app** (local R or Docker)
2. **Load a sample** — Select sample ID from dropdown
3. **Explore variants** — Click tabs for SNV/SV/CNV browsers
4. **Filter & visualize** — Use filters to subset variants
5. **Inspect details** — Click variant rows to view full annotations

---

## Troubleshooting

### GDS file not recognized
- Verify file has correct naming pattern (`*_SNV_IMPACT.gds`)
- Ensure SeqArray package is installed: `BiocManager::install("SeqArray")`
- Check GDS structure with: `R -e "gdsfmt::showfile('path/to/file.gds')"`

### AnnotSV TSV load fails
- Verify columns: `SV_ID`, `SV_type`, `SV_start`, `SV_end`, `Gene_name`, `ACMG_class`, `READ_SUPPORT_FILTERING`
- Check file is tab-separated, not comma-separated

### IMPACT-CNV TXT load fails
- Verify 6 columns (no header): `cnv_identifier`, `sample_interval`, `interpretation`, `user_note`, `date_and_time`, `username`
- Check sample_interval format: `<sample_id>.<chr>.<start>.<end>.<type>`

---

## Next Steps

- Read **[Methods Documentation](03-methods.md)** for technical details
- Explore **[Input Specifications](../schemas/01-input-specifications.md)** for file format details
- See **[Docker Deployment](02-docker-deployment.md)** for production setup

---

## Support

- **Issues**: [GitHub Issues](https://github.com/boehlernick/IMPACT-VIS/issues)
- **Discussions**: [GitHub Discussions](https://github.com/boehlernick/IMPACT-VIS/discussions)
- **Documentation**: [docs/](../) directory
