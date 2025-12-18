box::use(
  testthat[describe, expect_s3_class, expect_true, expect_type, it, test_that],
)

box::use(
  app/logic/tutorial,
)

describe("Tutorial module", {
  it("builds a valid Cicerone guide", {
    guide <- tutorial$build_tutorial(ns_prefix = "test-")
    expect_s3_class(guide, "Cicerone")
  })

  it("accepts custom namespace prefix", {
    guide <- tutorial$build_tutorial(ns_prefix = "custom-prefix-")
    expect_s3_class(guide, "Cicerone")
  })

  it("uses default namespace prefix when not specified", {
    guide <- tutorial$build_tutorial()
    expect_s3_class(guide, "Cicerone")
  })
})

test_that("build_tutorial returns Cicerone object", {
  guide <- tutorial$build_tutorial(ns_prefix = "app-")
  expect_s3_class(guide, "Cicerone")
  expect_type(guide, "environment")
})
