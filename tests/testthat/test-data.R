test_that("the 80/20 split matches the split every result was produced with", {
  s <- split_train_test(5893)
  expect_equal(length(s$train), 4714)
  expect_equal(length(s$test), 1179)
  expect_equal(head(s$train, 5), c(4829, 3705, 993, 2342, 3629))
  expect_equal(sum(s$train), 13898904)
  expect_equal(head(s$test, 3), c(1, 6, 22))
})

test_that("train and test rows are disjoint and cover every row", {
  s <- split_train_test(500)
  expect_length(intersect(s$train, s$test), 0)
  expect_setequal(c(s$train, s$test), 1:500)
})

test_that("the split is reproducible and depends on the seed", {
  expect_identical(split_train_test(300), split_train_test(300))
  expect_false(identical(split_train_test(300, seed = 1)$train, split_train_test(300, seed = 2)$train))
})

test_that("validate_tmd accepts the right shape", {
  expect_silent(validate_tmd(make_fake_tmd()))
})

test_that("validate_tmd rejects the wrong shape", {
  d <- make_fake_tmd()
  expect_error(validate_tmd(d[, -which(colnames(d) == "target")]), "time. and .target")
  expect_error(validate_tmd(d[, -2]), "36 sensor columns")
  bad <- d; bad$target[1] <- "Plane"
  expect_error(validate_tmd(bad), "Unexpected target")
  txt <- d; txt$sensor1 <- as.character(txt$sensor1)
  expect_error(validate_tmd(txt), "numeric")
})

test_that("load_tmd reads a valid file and explains a missing one", {
  dir <- tempfile(); dir.create(dir)
  expect_error(load_tmd(dir), "scripts/get_data.R")
  utils::write.csv(make_fake_tmd(), file.path(dir, TMD_FILE), row.names = FALSE)
  d <- load_tmd(dir)
  expect_equal(nrow(d), 50)
  expect_length(tmd_sensor_cols(d), 36)
})
