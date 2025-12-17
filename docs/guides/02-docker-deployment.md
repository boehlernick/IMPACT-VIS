# Building and Testing with Docker

This guide covers how to build the `IMPACT-VIS` Docker image and run tests inside it for reproducible validation.

## Prerequisites

- Docker installed and running
- Git repository cloned locally
- ~2–5 minutes for initial build (cached subsequent builds are faster)

## Quick Start

### Build the Image

From the repository root:

```bash
docker build -t impact-vis:latest .
```

This will:
1. Install R 4.5.1 and system dependencies
2. Copy the repository into the image
3. Install `renv` and restore all R packages from `renv.lock`

Build times:
- **First build**: 5–10 minutes (installing Bioconductor packages)
- **Subsequent builds**: 1–2 minutes (with cached layers)

### Run the Shiny App

```bash
docker run --rm -p 3838:3838 impact-vis:latest
```

Then open your browser to `http://localhost:3838`.

### Run Unit Tests

```bash
docker run --rm impact-vis:latest \
  R -e "if (!requireNamespace('testthat', quietly=TRUE)) install.packages('testthat', repos='https://cloud.r-project.org'); testthat::test_dir('tests/testthat', reporter='summary')"
```

This runs all tests in `tests/testthat/` and prints a summary.

### Run Interactive R Shell

For development or debugging:

```bash
docker run --rm -it impact-vis:latest R
```

Then in the R console:

```r
> source("app/logic/data_manager.R")
> df <- load_gds_data("app/data/sample_SNV_IMPACT.gds")
> head(df)
```

## Development with Live Reload

To mount your local directory for live code changes:

```bash
docker run --rm -p 3838:3838 \
  -v $(pwd):/srv/shiny-server \
  impact-vis:latest
```

Now edit R files locally; the app will reload automatically (if using Shiny's hot reload).

## Optimization Tips

### Layer Caching

Docker caches build layers. To speed up iterative builds:

1. **Modify `Dockerfile` strategically**: Put frequently-changing commands (COPY, RUN logic) near the end
2. **Separate concerns**: Install deps first, then copy app code
3. **Example**:
   ```dockerfile
   # This layer is cached longer
   FROM rocker/r-ver:4.5.1
   RUN apt-get update && apt-get install -y ... && rm -rf /var/lib/apt/lists/*
   RUN R -e "install.packages('renv')"
   
   # This layer is invalidated when app code changes
   COPY . /srv/shiny-server
   RUN R -e "renv::restore(prompt = FALSE)"
   ```

### Exclude Heavy Files

The `.dockerignore` file excludes large folders to reduce build context size:

```
renv/library/
renv/staging/
node_modules/
*.tar.gz
```

If you need to include additional files, update `.dockerignore`.

## Testing Workflow in CI

The GitHub Actions workflow `.github/workflows/test-in-docker.yml` automatically:
1. Checks out the repo
2. Builds the image
3. Runs tests inside the container
4. Reports results

To mimic this locally:

```bash
# Build
docker build -t impact-vis:latest .

# Run tests (same as CI)
docker run --rm impact-vis:latest \
  R -e "if (!requireNamespace('testthat', quietly=TRUE)) install.packages('testthat', repos='https://cloud.r-project.org'); testthat::test_dir('tests/testthat', reporter='summary')"

# Check the app starts
docker run --rm -p 3838:3838 impact-vis:latest &
sleep 5
curl http://localhost:3838
```

## Troubleshooting

### Build Fails: "Package XYZ not found"

This usually means a Bioconductor package is missing or incompatible with R 4.5.1.

**Solution**:
1. Check `renv.lock` to see if the package is listed
2. Try updating `renv.lock`: `R -e "renv::update()"`
3. If specific packages are problematic, consider updating `Dockerfile` to add system-level dependencies

### Container Runs Out of Memory

GDS operations can be memory-intensive. To increase Docker memory limit:

```bash
# Increase to 4GB
docker run --rm -p 3838:3838 -m 4g impact-vis:local
```

### Port Already in Use

If `3838` is already bound:

```bash
docker run --rm -p 4000:3838 impact-vis:local
# App available at http://localhost:4000
```

## Advanced: Multi-Stage Build (Optional)

For production deployments, consider a multi-stage build to reduce image size:

```dockerfile
# Stage 1: Build
FROM rocker/r-ver:4.5.1 as builder
RUN apt-get update && apt-get install -y ... && rm -rf /var/lib/apt/lists/*
COPY . /srv/shiny-server
RUN R -e "renv::restore(prompt = FALSE)"

# Stage 2: Runtime (smaller)
FROM rocker/r-ver:4.5.1
COPY --from=builder /srv/shiny-server /srv/shiny-server
# Only copy essential runtime packages, not build tools
```

This can reduce image size by 30–50% if you remove development/build dependencies from the runtime stage.

## Next Steps

- See [Quick Start Guide](01-quick-start.qmd) for usage examples
- See `CONTRIBUTING.md` for development guidelines
- See `RELEASE_ROADMAP.md` for planned work

## Questions?

Open an issue or check the troubleshooting section above.
