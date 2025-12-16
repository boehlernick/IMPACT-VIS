# Ensure box can find modules when tests run from project root or tests/testthat
# rhino::test_r() typically runs from project root
local({
  # Determine project root - look for rhino.yml or app.R
  find_project_root <- function() {
    candidates <- c(
      getwd(),
      normalizePath(".", mustWork = FALSE),
      normalizePath("..", mustWork = FALSE),
      normalizePath("../..", mustWork = FALSE)
    )

    for (candidate in candidates) {
      if (file.exists(file.path(candidate, "rhino.yml")) ||
          file.exists(file.path(candidate, "app.R"))) {
        return(candidate)
      }
    }
    # Fallback to current directory
    getwd()
  }

  project_root <- find_project_root()

  options(
    box.path = unique(c(
      getOption("box.path"),
      project_root
    ))
  )
})
