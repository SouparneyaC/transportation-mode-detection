test_that("hofa files are fetched from the pinned commit, not a moving branch", {
  expect_equal(HOFA_COMMIT, "493645e")
  expect_equal(hofa_url("M3.als.R"),
               "https://raw.githubusercontent.com/GuanglinHuang/hofa/493645e/R/M3.als.R")
  expect_length(HOFA_FILES, 6)
})

test_that("fetch_hofa does not re-download files that are already cached", {
  dest <- tempfile(); dir.create(dest)
  for (f in HOFA_FILES) writeLines("x <- 1", file.path(dest, f))
  expect_silent(fetch_hofa(dest))
  expect_equal(readLines(file.path(dest, "M2.pca.R")), "x <- 1")
})
