test_that("accuracy counts matching labels, ignoring factor versus character", {
  expect_equal(accuracy(c("a", "b", "b"), c("a", "b", "a")), 2 / 3)
  expect_equal(accuracy(factor(c("a", "b")), c("a", "b")), 1)
  expect_error(accuracy(c("a", "b"), c("a")))
})

test_that("cluster purity is 1 for pure clusters and falls when clusters mix", {
  truth <- c("x", "x", "y", "y")
  expect_equal(cluster_purity(c(1, 1, 2, 2), truth), 1)
  expect_equal(cluster_purity(c(1, 1, 1, 1), truth), 0.5)
  expect_equal(cluster_purity(c(1, 2, 1, 2), truth), 0.5)
})

test_that("collapse_vehicle merges Bus, Car and Train only", {
  y <- c("Bus", "Car", "Train", "Still", "Walking")
  out <- collapse_vehicle(y)
  expect_equal(as.character(out), c("Vehicle", "Vehicle", "Vehicle", "Still", "Walking"))
  expect_equal(levels(out), c("Still", "Vehicle", "Walking"))
})

test_that("assert_full_refit blocks a final fit on a partial training set", {
  expect_true(assert_full_refit(100, 100))
  expect_error(assert_full_refit(80, 100), "full training set")
})

test_that("train_xgb_tuned refits on every row and predicts valid labels", {
  skip_if_not_installed("xgboost")
  set.seed(3)
  n <- 90
  y <- factor(rep(c("a", "b", "c"), each = n / 3))
  X <- data.frame(f1 = rnorm(n) + as.integer(y) * 3, f2 = rnorm(n))
  fit <- train_xgb_tuned(X, y, max_rounds = 25)
  pred <- predict_xgb_stage(fit, X)
  expect_true(all(pred %in% levels(y)))
  expect_length(pred, n)
  expect_gt(accuracy(pred, y), 0.8)
})
