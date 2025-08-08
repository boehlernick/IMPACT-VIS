
# ─────────────────────────────────────────────────────────────────────────────
# Imports
# ─────────────────────────────────────────────────────────────────────────────

box::use(
  shiny[testServer],
  testthat[expect_true, test_that],
)

box::use(
  app/view/sidebar/sample_input[server],
)

# ─────────────────────────────────────────────────────────────────────────────
# Tests
# ─────────────────────────────────────────────────────────────────────────────

test_that("sample_input server loads without error", {
  testServer(server, {
    # No inputs or outputs yet, just confirming it loads
#    expect_true(TRUE)  # Replace with real expectations as logic is added
  })
})
