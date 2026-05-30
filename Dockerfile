
# -----------------------------------------------------------------------------
# Base: R 4.5.1 (Debian/Ubuntu) from Rocker
# -----------------------------------------------------------------------------
FROM rocker/r-ver:4.5.1

# Noninteractive apt
ENV DEBIAN_FRONTEND=noninteractive
# Optional: faster builds
ENV TZ=Etc/UTC
# Pin renv cache inside image so symlinks are valid at runtime
ENV RENV_PATHS_CACHE=/usr/local/lib/R/renv/cache

# -----------------------------------------------------------------------------
# 1) System prerequisites
#    - build-essential, pkg-config: compiler toolchain + metadata
#    - cmake: required when nloptr builds NLopt from bundled sources
#    - libnlopt-dev: system NLopt (>= 2.7.0) that nloptr can discover via pkg-config
#    - libcurl4-openssl-dev, libssl-dev: common for CRAN/BioC package builds
#    - libuv1-dev: required for the fs package and other transitive dependencies
# -----------------------------------------------------------------------------
RUN apt-get update -y && \
    apt-get install -y --no-install-recommends \
      build-essential \
      pkg-config \
      cmake \
      libnlopt-dev \
      libuv1-dev \
      libcurl4-openssl-dev \
      libssl-dev \
      libxml2-dev \
      zlib1g-dev \
      locales \
      ca-certificates \
      curl \
      git \
      && \
    rm -rf /var/lib/apt/lists/*

# -----------------------------------------------------------------------------
# 2) Locale
# -----------------------------------------------------------------------------
RUN sed -i 's/# en_US.UTF-8 UTF-8/en_US.UTF-8 UTF-8/' /etc/locale.gen && \
    locale-gen
ENV LANG=en_US.UTF-8
ENV LC_ALL=en_US.UTF-8

# -----------------------------------------------------------------------------
# 3) App layout and renv files (copy lockfile before restore for caching)
# -----------------------------------------------------------------------------
WORKDIR /app

# Copy only what affects dependency resolution first
# (Shiny app repos often have renv.lock; DESCRIPTION is optional)
COPY renv.lock ./
COPY renv/activate.R renv/settings.json ./renv/

# -----------------------------------------------------------------------------
# 4) Restore packages with Bioconductor 3.22 pinned (Fix 1: single quotes)
#    NOTE: renv::restore() requires renv.lock to exist in the workdir.
# -----------------------------------------------------------------------------
RUN mkdir -p ${RENV_PATHS_CACHE} && \
  R -q -e 'install.packages(c("renv","BiocManager","rhino"), repos="https://cloud.r-project.org"); \
       options(repos = BiocManager::repositories(version = "3.22")); \
       renv::settings$bioconductor.version("3.22"); \
       renv::restore(prompt = FALSE)'

# -----------------------------------------------------------------------------
# 5) Copy the rest of the source
# -----------------------------------------------------------------------------
COPY . .

# -----------------------------------------------------------------------------
# 6) (Optional) Run tests at build-time
# -----------------------------------------------------------------------------
# RUN R -q -e 'if (!requireNamespace("testthat", quietly=TRUE)) \
#                install.packages("testthat", repos="https://cloud.r-project.org"); \
#              testthat::test_dir("tests/testthat", reporter="summary")'

# -----------------------------------------------------------------------------
# 7) Serve the app
# -----------------------------------------------------------------------------
# Default host/port (overridable via PORT / SHINY_PORT)
ENV SHINY_HOST=0.0.0.0
ENV SHINY_PORT=3838

EXPOSE 3838
CMD ["R", "-q", "-e", "options(shiny.host=Sys.getenv('SHINY_HOST', '0.0.0.0'), shiny.port=as.integer(Sys.getenv('PORT', Sys.getenv('SHINY_PORT', '3838')))); rhino::app()"]
