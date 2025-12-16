# Ensure box can find modules when tests run from tests/testthat
options(
  box.path = unique(c(
    getOption("box.path"),
    normalizePath("."),
    normalizePath(".."),
    normalizePath("../..")
  ))
)
