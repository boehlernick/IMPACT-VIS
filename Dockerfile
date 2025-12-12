# Base image with R 4.5.1
FROM rocker/r-ver:4.5.1

# Install system dependencies
RUN apt-get update && apt-get install -y --no-install-recommends \
    libxml2-dev \
    libssl-dev \
    libcurl4-openssl-dev \
    libbz2-dev \
    liblzma-dev \
    libpcre2-dev \
    zlib1g-dev \
    cmake \
    libx11-dev \
    pandoc \
    make \
    gcc \
    g++ \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /srv/shiny-server

# Copy repository
COPY . /srv/shiny-server


# Use curl for downloads (more reliable in Docker)
ENV RENV_DOWNLOAD_FILE_METHOD=curl


# Install renv and BiocManager, set Bioconductor repos to 3.22, then restore
RUN R -e "install.packages(c('renv','BiocManager'), repos='https://cloud.r-project.org'); \
          options(repos = BiocManager::repositories(version = '3.22')); \
          renv::settings$bioconductor.version('3.22'); \
          renv::restore(prompt = FALSE)"



EXPOSE 3838

CMD ["R", "-e", "shiny::runApp('.', host='0.0.0.0', port=3838)"]