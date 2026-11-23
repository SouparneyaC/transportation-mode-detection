# Small, tested pieces of the modelling code. The same flawed "refit" pattern
# was once copied into three scripts (see docs/postmortems/xgboost-refit-bug.md),
# which is why shared logic lives here, written once.

#' Accuracy: the share of predictions that match the truth.
accuracy <- function(pred, truth) {
  stopifnot(length(pred) == length(truth))
  mean(as.character(pred) == as.character(truth))
}

#' Cluster purity: each cluster is credited with its most common true label.
#' Labels are used only to score the clusters, never to form them.
cluster_purity <- function(cluster, truth) {
  tab <- table(Cluster = cluster, TrueLabel = truth)
  sum(apply(tab, 1, max)) / length(truth)
}

#' Collapse Bus, Car and Train into one "Vehicle" class (first cascade stage).
collapse_vehicle <- function(y) {
  y <- as.character(y)
  y[y %in% c("Bus", "Car", "Train")] <- "Vehicle"
  factor(y, levels = c("Still", "Vehicle", "Walking"))
}

#' Guard against fitting a "final" model on less than the full training set.
#' A validation split may pick a hyperparameter, but the model that is scored
#' must be refit on every training row.
assert_full_refit <- function(n_final, n_train) {
  if (n_final != n_train) {
    stop("Final fit uses ", n_final, " rows but the training set has ", n_train,
         ". Refit on the full training set before scoring.")
  }
  invisible(TRUE)
}

#' Grid-search XGBoost on a validation split carved from X, then refit on ALL of X
#' at the best round count. Used for each stage of the cascaded classifier.
train_xgb_tuned <- function(X, y, seed = 2026, max_rounds = 500) {
  levels_y <- levels(y)
  y_int_local <- as.integer(y) - 1
  set.seed(seed)
  val_idx_local <- sample(seq_len(nrow(X)), round(nrow(X) * 0.2))
  fit_idx_local <- setdiff(seq_len(nrow(X)), val_idx_local)
  dtr <- xgboost::xgb.DMatrix(data = as.matrix(X[fit_idx_local, ]), label = y_int_local[fit_idx_local])
  dva <- xgboost::xgb.DMatrix(data = as.matrix(X[val_idx_local, ]), label = y_int_local[val_idx_local])

  grid <- expand.grid(max_depth = c(3, 4, 5, 6), eta = c(0.05, 0.1, 0.2), subsample = c(0.8, 1.0))
  grid$best_val_mlogloss <- NA; grid$best_round <- NA
  for (i in seq_len(nrow(grid))) {
    p_i <- list(objective = "multi:softprob", num_class = length(levels_y), eval_metric = "mlogloss",
                max_depth = grid$max_depth[i], eta = grid$eta[i],
                subsample = grid$subsample[i], colsample_bytree = 0.8)
    set.seed(seed)
    b_i <- xgboost::xgb.train(p_i, dtr, nrounds = max_rounds, evals = list(validation = dva), verbose = 0)
    log_i <- attr(b_i, "evaluation_log")
    grid$best_val_mlogloss[i] <- min(log_i$validation_mlogloss)
    grid$best_round[i] <- log_i$iter[which.min(log_i$validation_mlogloss)]
  }
  best_i <- which.min(grid$best_val_mlogloss)
  best_params <- list(objective = "multi:softprob", num_class = length(levels_y), eval_metric = "mlogloss",
                       max_depth = grid$max_depth[best_i], eta = grid$eta[best_i],
                       subsample = grid$subsample[best_i], colsample_bytree = 0.8)
  dtr_full <- xgboost::xgb.DMatrix(data = as.matrix(X), label = y_int_local)
  assert_full_refit(dim(dtr_full)[1], nrow(X))
  set.seed(seed)
  bst_f <- xgboost::xgb.train(best_params, dtr_full, nrounds = grid$best_round[best_i], verbose = 0)
  list(model = bst_f, levels = levels_y, best_params = best_params, best_round = grid$best_round[best_i])
}

#' Predict class labels from a fitted stage returned by train_xgb_tuned().
predict_xgb_stage <- function(fit, X) {
  prob <- stats::predict(fit$model, xgboost::xgb.DMatrix(data = as.matrix(X)))
  fit$levels[max.col(prob)]
}
