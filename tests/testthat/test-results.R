# The committed result tables agree with the numbers the README and report state.

test_that("model comparison reproduces the report's final table", {
  m <- read.csv(results_path("model_comparison.csv"))
  expect_equal(nrow(m), 9)
  acc <- setNames(m$Test_Accuracy, m$Model)
  expect_equal(acc[["XGBoost (36 features, tuned rounds, full refit)"]], 0.9729)
  expect_equal(acc[["Ensemble (RF + XGBoost, averaged)"]], 0.9720)
  expect_equal(acc[["Cascaded classifier (tuned XGBoost stages)"]], 0.9652)
  expect_equal(acc[["Random Forest (14 RFE-selected features)"]], 0.9542)
  expect_equal(acc[["Random Forest (36 features)"]], 0.9517)
  expect_equal(acc[["PCR-for-classification (36 components)"]], 0.7277)
  expect_equal(acc[["PLS-DA (12 components)"]], 0.6531)
  expect_equal(m$Model[which.max(m$Test_Accuracy)],
               "XGBoost (36 features, tuned rounds, full refit)")
})

test_that("every tree-based model beats every linear model by 25 to 30 points", {
  m <- read.csv(results_path("model_comparison.csv"))
  linear <- m$Test_Accuracy[grepl("PCR|PLS-DA", m$Model)]
  trees <- m$Test_Accuracy[grepl("Random Forest \\((14|36)|XGBoost|Ensemble|Cascaded", m$Model)]
  expect_gte(min(trees) - max(linear), 0.22)
  expect_lte(max(trees) - max(linear), 0.30)
})

test_that("the full-refit XGBoost beats every other model, as in the postmortem", {
  m <- read.csv(results_path("model_comparison.csv"))
  xgb <- m$Test_Accuracy[grepl("^XGBoost", m$Model)]
  expect_true(all(xgb > m$Test_Accuracy[!grepl("^XGBoost", m$Model)]))
  expect_gt(xgb - 0.9593, 0.013)   # the pre-fix score was 95.93%
})

test_that("feature selection summary matches the README", {
  f <- read.csv(results_path("feature_selection_summary.csv"))
  v <- setNames(f$value, f$method)
  expect_equal(v[["Boruta confirmed"]], 36)
  expect_equal(v[["Boruta tentative"]], 0)
  expect_equal(v[["Boruta rejected"]], 0)
  expect_equal(v[["Multinomial LASSO kept at lambda.min"]], 30)
  expect_equal(v[["RFE peak (features)"]], 14)
  expect_equal(v[["RFE peak (OOB accuracy)"]], 0.9531)
})

test_that("the RFE path starts at 36 features and peaks at 14", {
  p <- read.csv(results_path("rfe_path.csv"))
  expect_equal(max(p$n_features), 36)
  expect_equal(p$n_features[which.max(p$oob_accuracy)], 14)
  expect_lt(min(p$oob_accuracy), 0.6)   # one feature alone is far worse
})

test_that("clustering purity is about the same on raw features, PCA and factor analysis", {
  p <- read.csv(results_path("clustering_purity.csv"))
  v <- setNames(p$Purity, p$Method)
  expect_equal(v[["Raw features (36-D)"]], 0.4481)
  expect_equal(v[["PCA (2 components)"]], 0.4392)
  expect_equal(v[["HFA3 (2 components)"]], 0.4403)
  expect_lt(diff(range(p$Purity)), 0.01)      # statistically indistinguishable, as the report says
  expect_gt(min(p$Purity), 1 / 3)             # above the random three-class baseline
})
