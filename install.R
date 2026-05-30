# ===============================
# IMPACT-VIS Installation Script
# ===============================

message("Starting IMPACT-VIS setup...")

# ---- 1. Ensure renv is installed ----
if (!requireNamespace("renv", quietly = TRUE)) {
  install.packages("renv", repos = "https://cloud.r-project.org")
}

# Load renv
library(renv)

# ---- 2. Restore lockfile if it exists ----
if (file.exists("renv.lock")) {
  message("Restoring project environment from renv.lock...")
  renv::restore(prompt = FALSE)
} else {
  message("No renv.lock found. Installing from dependencies...")

  # ---- 3. Install Bioconductor manager ----
  if (!requireNamespace("BiocManager", quietly = TRUE)) {
    install.packages("BiocManager", repos = "https://cloud.r-project.org")
  }

  # ---- 4. Discover dependencies ----
  deps <- unique(renv::dependencies()$Package)

  # Remove base/recommended packages
  base_pkgs <- rownames(installed.packages(priority = "base"))
  recommended_pkgs <- rownames(installed.packages(priority = "recommended"))

  deps <- setdiff(deps, c(base_pkgs, recommended_pkgs))

  message("Installing project dependencies...")

  # ---- 5. Install CRAN + Bioconductor packages ----
  for (pkg in deps) {
    message(sprintf("Installing: %s", pkg))

    tryCatch({
      # Try CRAN first
      install.packages(pkg, repos = "https://cloud.r-project.org")
    }, error = function(e) {
      # Fallback to Bioconductor
      tryCatch({
        BiocManager::install(pkg, ask = FALSE, update = FALSE)
      }, error = function(e2) {
        message(sprintf("⚠️ Failed to install %s", pkg))
      })
    })
  }

  # ---- 6. Snapshot environment ----
  message("Creating renv.lock...")
  renv::snapshot(prompt = FALSE)
}

# ---- 7. Verify key runtime packages ----
required_runtime <- c(
  "shiny",
  "ggplot2",
  "plotly",
  "rhino"
)

missing_runtime <- required_runtime[
  !vapply(required_runtime, requireNamespace, logical(1), quietly = TRUE)
]

if (length(missing_runtime) > 0) {
  message("Installing missing runtime packages...")
  install.packages(missing_runtime, repos = "https://cloud.r-project.org")
}

# ---- 8. Final check ----
message("Validating installation...")

tryCatch({
  library(shiny)
  message("✅ Shiny loaded successfully")
}, error = function(e) {
  message("❌ Shiny failed to load")
})

# ---- 9. Done ----
message("✅ IMPACT-VIS setup complete!")
message("To run the app:")
message("  shiny::runApp('app')")