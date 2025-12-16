options(
	box.path = unique(c(
		getOption("box.path"),
		normalizePath("."),
		normalizePath(".."),
		normalizePath("../..")
	))
)

library(testthat)
test_dir("tests/testthat")
