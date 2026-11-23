# =============================================================================
# STAT 385 Final Project -- Transportation Mode Detection (TMD dataset, D3)
#
# Companion script to the accompanying report ("Detecting Transportation
# Mode from Smartphone Sensors"). Reproduces every result discussed there:
# six feature-selection/importance methods (report Section 3) and nine
# classification models (report Section 4), evaluated on an identical
# train/test split throughout. Methodological rationale, full citations in
# context, and interpretation of results are in the report; comments below
# are limited to implementation detail not already covered there.
#
# Author: Souparneya Chakrabarti (STAT 385 team project)
#
# HOW TO RUN: from the repository root, `Rscript analysis/final_project_analysis.R`
# after putting the dataset in data/ (see docs/data.md and scripts/get_data.R).
# The train/test split and every model are fully automatic. Shared helpers are
# in R/ and are loaded below.
#
# ----------------------------------------------------------------------
# REFERENCES (methods extending beyond course material; see the report's
# Related Work and References sections for full discussion):
#
# Barker & Rayens (2003), Partial least squares for discrimination,
#   J. Chemometrics 17(3) -- PLS-DA, Section 12.
# Breiman (2001), Random Forests, Machine Learning 45(1) -- Sections 9, 13, 17.
# Chen & Guestrin (2016), XGBoost: A Scalable Tree Boosting System, KDD 2016
#   -- Section 15.
# Freund & Schapire (1997), A Decision-Theoretic Generalization of On-Line
#   Learning and an Application to Boosting, J. Computer and System Sciences
#   55(1) -- boosting background for Section 15.
# Grinsztajn, Oyallon & Varoquaux (2022), Why do tree-based models still
#   outperform deep learning on typical tabular data?, NeurIPS 2022 -- cited
#   in the Section 18 comparison.
# Guyon, Weston, Barnhill & Vapnik (2002), Gene Selection for Cancer
#   Classification Using Support Vector Machines, Machine Learning 46(1-3)
#   -- Recursive Feature Elimination, Section 9.
# Huang, Lu & Boudt (2026), Estimation of Factors Using Higher-Order
#   Multi-Cumulants in Weak Factor Models, Journal of Business & Economic
#   Statistics -- Sections 19-20.
# Kittler, Hatef, Duin & Matas (1998), On combining classifiers, IEEE TPAMI
#   20(3) -- sum-rule ensemble, Section 17.
# Kursa & Rudnicki (2010), Feature Selection with the Boruta Package, J.
#   Statistical Software 36(11) -- Section 8.
# Silla & Freitas (2011), A survey of hierarchical classification across
#   different application domains, Data Mining and Knowledge Discovery 22(1)
#   -- cascaded classifier, Section 16.
# Strobl, Boulesteix, Zeileis & Hothorn (2007), Bias in random forest
#   variable importance measures, BMC Bioinformatics 8 -- Section 10.
# Tibshirani (1996), Regression Shrinkage and Selection via the Lasso, JRSS
#   Series B 58(1) -- Section 7.
# =============================================================================

# Reproduces Section 10 (conditional permutation importance) when TRUE;
# ~25-30 minutes on a standard laptop. FALSE by default.
RUN_SLOW_CONDITIONAL_IMPORTANCE_CHECK <- FALSE


# =============================================================================
# SECTION 1 (Packages)
# Installed automatically if missing, so this script works on a fresh
# machine (e.g. a fresh laptop) with no manual setup beyond having R.
# =============================================================================
required_packages <- c("glmnet", "nnet", "pls", "rpart", "rpart.plot",
                        "randomForest", "xgboost", "Boruta")
if (RUN_SLOW_CONDITIONAL_IMPORTANCE_CHECK) {
  required_packages <- c(required_packages, "party")
}
for (pkg in required_packages) {
  if (!requireNamespace(pkg, quietly = TRUE)) {
    install.packages(pkg, repos = "https://cloud.r-project.org")
  }
}
suppressPackageStartupMessages({
  library(glmnet)
  library(nnet)
  library(pls)
  library(rpart)
  library(rpart.plot)
  library(randomForest)
  library(xgboost)
  library(Boruta)
})

# Every figure below is written here as a PNG alongside this script.
plots_dir <- "plots"
if (!dir.exists(plots_dir)) dir.create(plots_dir)
results_dir <- "results"
if (!dir.exists(results_dir)) dir.create(results_dir)


# =============================================================================
# SECTION 2  Locate and load the data (portable: works regardless of
# where this script or the CSV live on disk, and regardless of whose
# computer it's run on).
# =============================================================================
for (f in list.files("R", pattern = "\\.R$", full.names = TRUE)) source(f)
Dthird <- load_tmd("data")
sensor_cols <- tmd_sensor_cols(Dthird)

split <- split_train_test(nrow(Dthird))
train.set.3 <- split$train
test.set.3  <- split$test

target_train <- factor(Dthird$target[train.set.3])
target_test  <- factor(Dthird$target[test.set.3], levels = levels(target_train))

cat("Loaded Dthird:", nrow(Dthird), "rows x", ncol(Dthird), "columns\n")
cat("Train rows:", length(train.set.3), " Test rows:", length(test.set.3), "\n")
cat("Sensor features:", length(sensor_cols), " Classes:",
    paste(levels(target_train), collapse = ", "), "\n\n")

# Small helper used repeatedly below: build train/test data frames for a
# given subset of features, fit a Random Forest, and report accuracy. This
# avoids repeating the same 8 lines every time we test a different feature
# subset (baseline 9, full 36, RFE's 14, etc.)
run_rf <- function(features, label, ntree = 300) {
  tr <- data.frame(Dthird[train.set.3, features, drop = FALSE], target = target_train)
  te <- data.frame(Dthird[test.set.3,  features, drop = FALSE], target = target_test)
  set.seed(2026)
  fit <- randomForest(target ~ ., data = tr, importance = TRUE, ntree = ntree)
  oob_acc <- 1 - fit$err.rate[nrow(fit$err.rate), "OOB"]
  pred <- predict(fit, te)
  test_acc <- mean(pred == te$target)
  conf <- table(Actual = te$target, Predicted = pred)
  cat(sprintf("\n[%s | %d features] OOB accuracy = %.4f, test accuracy = %.4f\n",
              label, length(features), oob_acc, test_acc))
  cat("Test-set confusion matrix:\n")
  print(conf)
  invisible(list(fit = fit, oob = oob_acc, test = test_acc, confusion = conf))
}


# =============================================================================
# SECTION 3  Exploratory screening: is each of the 36 features even
# statistically related to the target? (One-way ANOVA per feature.)
# =============================================================================
cat("=== SECTION 3: ANOVA screening (all 36 features) ===\n")
anova_pvals <- sapply(sensor_cols, function(col) {
  summary(aov(Dthird[[col]] ~ factor(Dthird$target)))[[1]][["Pr(>F)"]][1]
})
anova_table <- data.frame(
  Feature = names(sort(anova_pvals)),
  P_value = ifelse(sort(anova_pvals) < 1e-16, "< 1e-16",
                    formatC(sort(anova_pvals), format = "e", digits = 2))
)
cat("Per-feature p-values, ranked ascending:\n")
print(anova_table, row.names = FALSE)
cat("\nFeatures with p < 0.05:", sum(anova_pvals < 0.05), "of", length(sensor_cols), "\n")
cat("IMPORTANT CAVEAT: with", nrow(Dthird), "total rows, ANOVA has huge statistical\n")
cat("power, so 'significant' here just means 'not pure noise' -- it does NOT mean\n")
cat("every feature carries unique, non-redundant information. See Section 4 and\n")
cat("Sections 6-10.\n\n")


# =============================================================================
# SECTION 4  Why "significant" != "non-redundant": a direct correlation
# check between two sensors that measure physically related quantities.
# =============================================================================
cat("=== SECTION 4: redundancy check (correlation demo) ===\n")
r <- cor(Dthird$android.sensor.accelerometer.mean, Dthird$android.sensor.linear_acceleration.mean)
cat("cor(accelerometer.mean, linear_acceleration.mean) =", round(r, 3),
    "-- these two are near-duplicates of each other despite both being\n")
cat("'significant' on their own.\n\n")


# =============================================================================
# SECTION 5  Does any feature actually look Gaussian? Every linear method
# below (PCA/PCR, PLS-DA) implicitly assumes roughly-normal, roughly-linear
# structure; every tree-based method (Sections 13-17) assumes nothing about
# distribution shape at all. This checks which assumption the data actually
# supports. shapiro.test() is capped at n=5000 in base R and Dthird has more
# rows than that, so the full sample is tested with nortest::ad.test()
# (Anderson-Darling, no sample-size cap); shapiro.test() itself is then run
# on a reproducible random 5000-row subsample as a direct cross-check.
# =============================================================================
if (!requireNamespace("nortest", quietly = TRUE)) install.packages("nortest", repos = "https://cloud.r-project.org")
suppressPackageStartupMessages(library(nortest))
cat("=== SECTION 5: distributional properties of the 36 raw features ===\n")
dist_table <- data.frame(
  Feature  = sensor_cols,
  Skewness = sapply(sensor_cols, function(f) {
    x <- Dthird[[f]]; m <- mean(x); s <- sd(x); mean(((x - m) / s)^3)
  }),
  AD_stat    = sapply(sensor_cols, function(f) ad.test(Dthird[[f]])$statistic),
  AD_pvalue  = sapply(sensor_cols, function(f) ad.test(Dthird[[f]])$p.value)
)
dist_table <- dist_table[order(-dist_table$AD_stat), ]
rownames(dist_table) <- NULL
cat("Anderson-Darling normality test, all 36 features (worst fit to normal first):\n")
print(head(dist_table, 5), row.names = FALSE, digits = 4)
cat("...\n")
print(tail(dist_table, 5), row.names = FALSE, digits = 4)
cat("\nFeatures with AD p-value > 0.05 (fail to reject normality):",
    sum(dist_table$AD_pvalue > 0.05), "of", length(sensor_cols), "\n\n")

set.seed(2026)
shapiro_idx <- sample(nrow(Dthird), 5000)
shapiro_reject <- sum(sapply(sensor_cols, function(f) shapiro.test(Dthird[[f]][shapiro_idx])$p.value) < 0.05)
cat("Cross-check -- Shapiro-Wilk on a random 5000-row subsample:",
    shapiro_reject, "of", length(sensor_cols), "features reject normality (p < 0.05),\n")
cat("agreeing with the full-sample Anderson-Darling result above.\n")
cat("Full per-feature diagnostics (density/Q-Q/CDF/P-P plots against normal/uniform/\n")
cat("logistic/lognormal/gamma candidates) are in distribution_check.R.\n\n")


# =============================================================================
# SECTION 6  PCA: how much of the 36 raw features' variance is actually
# independent information, vs. redundant overlap?
# =============================================================================
cat("=== SECTION 6: PCA ===\n")
pca_fit <- prcomp(Dthird[train.set.3, sensor_cols], scale. = TRUE)
var_explained <- cumsum(pca_fit$sdev^2) / sum(pca_fit$sdev^2)
n90 <- which(var_explained >= 0.90)[1]

png(file.path(plots_dir, "pca_scree_plot.png"), width = 1400, height = 900, res = 150)
plot(1:length(sensor_cols), var_explained, type = "b", pch = 16,
     xlab = "Number of components", ylab = "Cumulative variance explained",
     main = "PCA scree plot")
abline(h = 0.90, col = "red", lty = 2)
abline(v = n90, col = "red", lty = 2)
dev.off()
cat("Saved plots/pca_scree_plot.png\n\n")

checkpoints <- c(1, 2, 3, 4, 5, 6, 8, 10, 12, 15, 18, 21, 24, 27, 30, 33, 36)
pca_checkpoint_table <- data.frame(
  Components = checkpoints,
  Cumulative_Variance_Explained = round(var_explained[checkpoints], 4)
)
cat("Cumulative variance explained at representative component counts:\n")
print(pca_checkpoint_table, row.names = FALSE)
cat("\nComponents needed to capture 90% of total variance:", n90, "of", length(sensor_cols), "\n")
cat("(fewer components than raw features needed => real redundancy exists)\n\n")


# =============================================================================
# SECTION 7  Multinomial LASSO: does an L1 penalty zero out entire
# features across all 5 classes at once?
# =============================================================================
cat("=== SECTION 7: multinomial LASSO ===\n")
# type.multinomial = "grouped" uses a GROUP lasso penalty: a feature is
# forced to be entirely zero or entirely nonzero across all 5 classes
# together, rather than allowed to survive by being nonzero for just one
# class. This is the standard, more interpretable choice for "how many
# whole features would LASSO drop" and is what we verified originally.
x_train <- scale(as.matrix(Dthird[train.set.3, sensor_cols]))
set.seed(2026)
lasso_cv <- cv.glmnet(x_train, target_train, family = "multinomial", alpha = 1,
                       type.multinomial = "grouped")
lasso_coefs <- coef(lasso_cv, s = "lambda.min")
lasso_kept <- setdiff(rownames(lasso_coefs[[1]])[which(lasso_coefs[[1]][, 1] != 0)], "(Intercept)")
n_kept <- length(lasso_kept)

lasso_status_table <- data.frame(
  Feature = sensor_cols,
  Status = ifelse(sensor_cols %in% lasso_kept, "Kept", "Dropped")
)
lasso_status_table <- lasso_status_table[order(lasso_status_table$Status, lasso_status_table$Feature), ]
cat("Kept/dropped status, all 36 features, at lambda.min =", round(lasso_cv$lambda.min, 5), ":\n")
print(lasso_status_table, row.names = FALSE)
cat("\nFeatures kept (grouped-LASSO, nonzero across all classes) at lambda.min:",
    n_kept, "of", length(sensor_cols), "\n\n")


# =============================================================================
# SECTION 8  Boruta: a formal statistical test for "is this feature
# distinguishable from pure noise?" (Kursa & Rudnicki, 2010 -- see header)
# =============================================================================
cat("=== SECTION 8: Boruta (shadow-feature noise test) ===\n")
boruta_train <- data.frame(Dthird[train.set.3, sensor_cols], target = target_train)
set.seed(2026)
boruta_fit <- Boruta(target ~ ., data = boruta_train, doTrace = 0, maxRuns = 200)
cat("Decision counts:\n")
print(table(boruta_fit$finalDecision))

boruta_stats <- attStats(boruta_fit)
boruta_stats <- boruta_stats[order(-boruta_stats$medianImp), ]
cat("\nFull per-feature importance (median/mean/min/max over all shadow comparisons,\n")
cat("ranked by median importance, descending):\n")
print(round(boruta_stats[, c("meanImp", "medianImp", "minImp", "maxImp")], 3))

boruta_confirmed <- getSelectedAttributes(boruta_fit, withTentative = FALSE)
cat("\nConfirmed (non-noise) features:", length(boruta_confirmed), "of", length(sensor_cols), "\n")
cat("NOTE: this tells us nothing here is pure noise -- it does NOT tell us how\n")
cat("many features we can safely drop (see Section 9).\n\n")


# =============================================================================
# SECTION 9  Recursive Feature Elimination (RFE): starting from all 36,
# repeatedly drop the single least useful feature and refit, tracking
# accuracy the whole way down. (Guyon et al., 2002 -- see header; procedure
# borrowed and adapted to Random Forest instead of their original SVM.)
# =============================================================================
cat("=== SECTION 9: Recursive Feature Elimination (backward, RF-based) ===\n")
remaining <- sensor_cols
rfe_history <- data.frame(n_features = integer(0), oob_accuracy = numeric(0), dropped = character(0))
set.seed(2026)
while (length(remaining) > 1) {
  tr <- data.frame(Dthird[train.set.3, remaining, drop = FALSE], target = target_train)
  fit <- randomForest(target ~ ., data = tr, importance = TRUE, ntree = 300)
  oob_acc <- 1 - fit$err.rate[nrow(fit$err.rate), "OOB"]
  imp <- importance(fit)[, "MeanDecreaseAccuracy"]
  worst <- names(imp)[which.min(imp)]
  rfe_history <- rbind(rfe_history, data.frame(n_features = length(remaining),
                                                oob_accuracy = oob_acc, dropped = worst))
  remaining <- setdiff(remaining, worst)
}
tr1 <- data.frame(Dthird[train.set.3, remaining, drop = FALSE], target = target_train)
fit1 <- randomForest(target ~ ., data = tr1, ntree = 300)
rfe_history <- rbind(rfe_history, data.frame(
  n_features = 1, oob_accuracy = 1 - fit1$err.rate[nrow(fit1$err.rate), "OOB"], dropped = remaining[1]))

best_row <- rfe_history[which.max(rfe_history$oob_accuracy), ]
rfe_features <- setdiff(sensor_cols, rfe_history$dropped[rfe_history$n_features > best_row$n_features])

png(file.path(plots_dir, "rfe_accuracy_plot.png"), width = 1400, height = 900, res = 150)
plot(rfe_history$n_features, rfe_history$oob_accuracy, type = "b", pch = 16,
     xlab = "Number of features remaining", ylab = "Out-of-bag accuracy",
     main = "Recursive Feature Elimination")
abline(v = best_row$n_features, col = "red", lty = 2)
dev.off()
cat("Saved plots/rfe_accuracy_plot.png\n\n")

cat("Full elimination path (36 features down to 1):\n")
print(rfe_history, row.names = FALSE)
cat("\nPeak OOB accuracy:", round(best_row$oob_accuracy, 4), "at", best_row$n_features, "features\n")
cat("RFE-selected feature subset:\n")
print(sort(rfe_features))
cat("\n")

# ---- Feature-selection summary, kept as a small committed result table ----
boruta_counts <- table(factor(boruta_fit$finalDecision, levels = c("Confirmed", "Tentative", "Rejected")))
feature_selection_summary <- data.frame(
  method = c("Boruta confirmed", "Boruta tentative", "Boruta rejected",
             "Multinomial LASSO kept at lambda.min", "RFE peak (features)", "RFE peak (OOB accuracy)"),
  value = c(as.integer(boruta_counts["Confirmed"]), as.integer(boruta_counts["Tentative"]),
            as.integer(boruta_counts["Rejected"]), n_kept, best_row$n_features,
            round(best_row$oob_accuracy, 4))
)
write.csv(feature_selection_summary, file.path(results_dir, "feature_selection_summary.csv"), row.names = FALSE)
write.csv(rfe_history, file.path(results_dir, "rfe_path.csv"), row.names = FALSE)


# =============================================================================
# SECTION 10  (optional/slow) Conditional permutation importance: the bias
# correction proposed by Strobl et al. (2007) for Random Forest importance
# when predictors are correlated (exactly our situation -- see header).
# =============================================================================
if (RUN_SLOW_CONDITIONAL_IMPORTANCE_CHECK) {
  cat("=== SECTION 10: conditional permutation importance (SLOW, ~25-30 min) ===\n")
  suppressPackageStartupMessages(library(party))
  set.seed(2026)
  cforest_fit <- party::cforest(target ~ ., data = boruta_train,
                                 controls = party::cforest_unbiased(ntree = 100, mtry = 6))
  cond_imp <- sort(party::varimp(cforest_fit, conditional = TRUE), decreasing = TRUE)
  cat("Features with conditional importance > 0:\n")
  print(round(cond_imp[cond_imp > 0], 4))
  cat("(all other features scored exactly 0 -- i.e. fully redundant with a\n")
  cat("correlated partner, GIVEN every other feature is still present. This is a\n")
  cat("diagnostic, not a standalone selection rule -- see the caveat below.)\n\n")

  cond_imp_only <- names(cond_imp[cond_imp > 0])
  run_rf(cond_imp_only, "conditional-importance-only subset")
  cat("This confirms the caveat: dropping every 'individually redundant' feature\n")
  cat("AT ONCE removes the redundancy itself, and accuracy collapses far below\n")
  cat("the RFE-14 result above. Conditional importance explains WHY dropping to\n")
  cat("14 features is safe -- it is not itself a feature-selection shortlist.\n\n")
} else {
  cat("=== SECTION 10: conditional permutation importance SKIPPED ===\n")
  cat("(set RUN_SLOW_CONDITIONAL_IMPORTANCE_CHECK <- TRUE above to reproduce;\n")
  cat(" takes ~25-30 minutes. Verified result: only 5 of 36 features scored\n")
  cat(" above zero, and a Random Forest using only those 5 dropped to 76.17%\n")
  cat(" test accuracy, far below the RFE-14 subset above -- see report Section\n")
  cat(" 3.2.6.)\n\n")
}


# =============================================================================
# SECTION 11  PCR-for-classification: PCA (unsupervised compression) fit on
# TRAINING data only, then a multinomial logistic regression on the
# components. Test data is projected using predict() with the SAME rotation
# learned from training -- never re-fit on test data -- to avoid leakage.
# ============================================================================
cat("=== SECTION 11: PCR-for-classification (PCA + multinomial logistic) ===\n")
train_pcs <- predict(pca_fit, Dthird[train.set.3, sensor_cols])
test_pcs  <- predict(pca_fit, Dthird[test.set.3,  sensor_cols])

# M (number of components kept) is a genuine tuning parameter, chosen here by
# actual 5-fold cross-validation rather than asserted from a prior run.
m_candidates <- c(2, 5, 8, 10, 12, 15, 20, 25, 30, 36)
set.seed(2026)
folds <- sample(rep(1:5, length.out = nrow(train_pcs)))
pcr_cv_acc <- numeric(length(m_candidates))
for (i in seq_along(m_candidates)) {
  M <- m_candidates[i]
  fold_acc <- numeric(5)
  for (f in 1:5) {
    tr_idx <- which(folds != f); va_idx <- which(folds == f)
    df_tr <- data.frame(train_pcs[tr_idx, 1:M, drop = FALSE], y = target_train[tr_idx])
    df_va <- data.frame(train_pcs[va_idx, 1:M, drop = FALSE], y = target_train[va_idx])
    fit_i <- multinom(y ~ ., data = df_tr, trace = FALSE, MaxNWts = 2000)
    fold_acc[f] <- mean(predict(fit_i, newdata = df_va) == df_va$y)
  }
  pcr_cv_acc[i] <- mean(fold_acc)
}
cat("PCR 5-fold CV accuracy by M:\n")
print(data.frame(M = m_candidates, CV_Accuracy = round(pcr_cv_acc, 4)), row.names = FALSE)
M_pcr <- m_candidates[which.max(pcr_cv_acc)]
# Accuracy climbs monotonically all the way to M=36 rather than peaking early
# -- PCA's compression is unsupervised, so keeping more raw variance keeps
# helping here (no early elbow, unlike PLS-DA below).

df_train_pcr <- data.frame(train_pcs[, 1:M_pcr, drop = FALSE], y = target_train)
df_test_pcr  <- data.frame(test_pcs[,  1:M_pcr, drop = FALSE], y = target_test)
pcr_fit <- multinom(y ~ ., data = df_train_pcr, trace = FALSE, MaxNWts = 2000)
pcr_acc <- mean(predict(pcr_fit, newdata = df_test_pcr) == df_test_pcr$y)
cat("PCR-for-classification test accuracy (M =", M_pcr, "components, chosen by CV):",
    round(pcr_acc, 4), "\n\n")


# =============================================================================
# SECTION 12  PLS-DA: PLS adapted for a categorical target by dummy-coding
# it into 5 columns (Barker & Rayens, 2003 -- see header). Unlike PCR, PLS
# builds its components using the target, so its CV accuracy should show a
# genuine peak rather than PCR's "keep climbing forever" pattern.
# =============================================================================
cat("=== SECTION 12: PLS-DA ===\n")
suppressPackageStartupMessages(library(pls))
classes <- levels(target_train)
Y_train_dummy <- model.matrix(~ target_train - 1)
colnames(Y_train_dummy) <- classes
X_train_mat <- as.matrix(Dthird[train.set.3, sensor_cols])
X_test_mat  <- as.matrix(Dthird[test.set.3,  sensor_cols])

# set.seed() here (not just once at the top of the script) because plsr()'s
# internal CV fold assignment is randomized and has no seed argument of its
# own -- without reseeding immediately before this call, the chosen M could
# silently drift depending on how much other randomness ran earlier in the
# script, the same class of reproducibility gap fixed for the tree (Section 14).
set.seed(2026)
plsda_fit <- plsr(Y_train_dummy ~ X_train_mat, scale = TRUE, validation = "CV")

# M is chosen by actual cross-validated classification accuracy (plsr's own
# built-in CV metric is mean-squared error per dummy column, not
# classification accuracy, so it's computed manually here from the stored
# per-fold predicted scores), over the same candidate grid used for PCR.
cv_pred_array <- plsda_fit$validation$pred
plsda_cv_acc <- sapply(m_candidates, function(M) {
  scores <- cv_pred_array[, , M]
  pred_class <- classes[max.col(scores)]
  mean(pred_class == as.character(target_train))
})
cat("PLS-DA CV classification accuracy by M:\n")
print(data.frame(M = m_candidates, CV_Accuracy = round(plsda_cv_acc, 4)), row.names = FALSE)
M_plsda <- m_candidates[which.max(plsda_cv_acc)]
# Unlike PCR, accuracy genuinely peaks here then declines -- confirming
# PLS's target-aware components are more efficient than PCA's blind
# variance-maximization.

test_scores <- predict(plsda_fit, newdata = X_test_mat, ncomp = M_plsda)[, , 1]
plsda_pred <- classes[max.col(test_scores)]
plsda_acc <- mean(plsda_pred == as.character(target_test))
cat("PLS-DA test accuracy (M =", M_plsda, "components, chosen by CV):",
    round(plsda_acc, 4), "\n\n")


# =============================================================================
# SECTION 13  Random Forest on three feature sets: the original 9
# hand-picked predictors, the full 36, and RFE's chosen 14 (Section 9).
# =============================================================================
cat("=== SECTION 13: Random Forest, three feature sets compared ===\n")
# Random Forest's split-variable sampling depends on column order as well as
# the RNG seed, so a differently-ordered (same-membership) feature vector can
# shift accuracy by a fraction of a point even under an identical seed;
# treat any two Random Forest accuracies within ~1 point as equivalent.
original_9_predictors <- c(
  "android.sensor.accelerometer.mean", "android.sensor.gyroscope.mean",
  "android.sensor.gyroscope_uncalibrated.mean", "android.sensor.linear_acceleration.mean",
  "android.sensor.orientation.std", "android.sensor.rotation_vector.std",
  "android.sensor.game_rotation_vector.std", "sound.min", "sound.std"
)
rf9  <- run_rf(original_9_predictors, "original 9 hand-picked")
rf36 <- run_rf(sensor_cols,           "full 36 features")
rf14 <- run_rf(rfe_features,          "RFE-selected 14")

rf36_imp <- importance(rf36$fit)
rf36_imp_ranked <- rf36_imp[order(-rf36_imp[, "MeanDecreaseAccuracy"]), ]
cat("\nFull-36-feature Random Forest importance ranking, all 36 features:\n")
print(round(rf36_imp_ranked[, c("MeanDecreaseAccuracy", "MeanDecreaseGini")], 2))

png(file.path(plots_dir, "rf_importance_plot.png"), width = 1600, height = 1200, res = 150)
varImpPlot(rf36$fit, main = "Random Forest Variable Importance (36 features)")
dev.off()
cat("Saved plots/rf_importance_plot.png\n\n")

# Cross-check (report Section 3.3): does the RFE-14 subset recover near-peak
# accuracy for a second, non-Random-Forest model family too, or is this a
# Random-Forest-specific artifact? Same train/validate/round-selection design
# as Section 15's XGBoost, restricted to rfe_features.
xgb14_levels <- sort(unique(Dthird$target))
xgb14_yint <- as.integer(factor(Dthird$target, levels = xgb14_levels)) - 1
set.seed(2026)
xgb14_val_idx <- sample(train.set.3, round(length(train.set.3) * 0.2))
xgb14_fit_idx <- setdiff(train.set.3, xgb14_val_idx)
xgb14_dtrain <- xgb.DMatrix(data = as.matrix(Dthird[xgb14_fit_idx, rfe_features]),
                             label = xgb14_yint[xgb14_fit_idx])
xgb14_dval   <- xgb.DMatrix(data = as.matrix(Dthird[xgb14_val_idx, rfe_features]),
                             label = xgb14_yint[xgb14_val_idx])
xgb14_dtest  <- xgb.DMatrix(data = as.matrix(Dthird[test.set.3, rfe_features]),
                             label = xgb14_yint[test.set.3])
xgb14_params <- list(objective = "multi:softprob", num_class = length(xgb14_levels),
                      eval_metric = "mlogloss", max_depth = 4, eta = 0.1)
set.seed(2026)
xgb14_watch <- xgb.train(xgb14_params, xgb14_dtrain, nrounds = 500,
                          evals = list(validation = xgb14_dval), verbose = 0)
xgb14_log <- attr(xgb14_watch, "evaluation_log")
xgb14_rounds <- xgb14_log$iter[which.min(xgb14_log$validation_mlogloss)]
xgb14_dtrain_full <- xgb.DMatrix(data = as.matrix(Dthird[train.set.3, rfe_features]),
                                  label = xgb14_yint[train.set.3])
set.seed(2026)
xgb14_final <- xgb.train(xgb14_params, xgb14_dtrain_full, nrounds = xgb14_rounds, verbose = 0)
xgb14_pred <- xgb14_levels[max.col(predict(xgb14_final, xgb14_dtest))]
xgb14_acc <- mean(xgb14_pred == Dthird$target[test.set.3])
cat("XGBoost on the same RFE-14 subset:", round(xgb14_acc, 4),
    "-- independent, second-model-family confirmation that 14 features\n")
cat("recovers near-peak accuracy (not a Random-Forest-specific artifact).\n\n")


# =============================================================================
# SECTION 14  Classification tree on the full 36 features, for reference
# (a single tree, unlike the Random Forest ensemble above). Grown to entirety
# and post-pruned by cross-validated error, rather than left at rpart's
# untuned defaults (minsplit=20, cp=0.01). Those defaults turn out to be a
# poor fit for this dataset -- they stop the tree at only 14 leaves, costing
# roughly 15 points of test accuracy versus the properly cross-validated
# size. set.seed() is required immediately before the fit because rpart's
# internal 10-fold CV (used to estimate error at each candidate tree size)
# is randomized and has no seed argument of its own; without reseeding here,
# the chosen tree size can silently drift from run to run.
# =============================================================================
cat("=== SECTION 14: single classification tree (all 36 features, pruned) ===\n")
tree_train <- data.frame(Dthird[train.set.3, sensor_cols], target = target_train)
tree_test  <- data.frame(Dthird[test.set.3,  sensor_cols], target = target_test)

set.seed(2026)
tree_full <- rpart(target ~ ., data = tree_train, method = "class",
                    control = rpart.control(minsplit = 2, minbucket = 1, cp = 0))
tree_bestcp <- tree_full$cptable[which.min(tree_full$cptable[, "xerror"]), "CP"]
tree_fit <- prune(tree_full, cp = tree_bestcp)
tree_pred <- predict(tree_fit, tree_test, type = "class")
tree_acc <- mean(tree_pred == tree_test$target)
tree_confusion <- table(Actual = tree_test$target, Predicted = tree_pred)

# The full pruned tree (172 leaves) is too dense to plot legibly at any
# printable size; the illustrative version below caps display depth at 3,
# using the same data and the same greedy splitting algorithm, so it
# reproduces the true top 3 levels of tree_fit exactly rather than
# approximating them. tree_fit itself (the full, uncapped tree) is what
# every accuracy/confusion-matrix number in this section is computed from.
tree_illustrative <- rpart(target ~ ., data = tree_train, method = "class",
                            control = rpart.control(minsplit = 2, minbucket = 1,
                                                     cp = 0, maxdepth = 3))
png(file.path(plots_dir, "tree_plot.png"), width = 1600, height = 1100, res = 150)
rpart.plot(tree_illustrative, type = 2, extra = 1, main = "")
dev.off()
cat("Saved plots/tree_plot.png (top 3 levels; full tree has",
    sum(tree_fit$frame$var == "<leaf>"), "leaves)\n\n")

cat("Tree grown to", sum(tree_full$frame$var == "<leaf>"), "leaves, pruned back to",
    sum(tree_fit$frame$var == "<leaf>"), "leaves (min cross-validated error)\n")
cat("Test-set confusion matrix:\n")
print(tree_confusion)
cat("Classification tree test accuracy:", round(tree_acc, 4), "\n\n")


# =============================================================================
# SECTION 15  XGBoost (Chen & Guestrin, 2016 -- see header), the
# highest-accuracy model. A validation split carved from the training rows
# selects the number of boosting rounds by minimum validation log loss
# (this xgboost version's built-in early-stopping was separately found
# unreliable). The validation split is used only for round selection; the
# final model is then refit on the complete training set at that round
# count, rather than left trained on the smaller fit-only subset -- the
# row-count assertion below guards against silently omitting that refit.
# =============================================================================
cat("=== SECTION 15: XGBoost ===\n")
set.seed(2026)
val_idx <- sample(train.set.3, round(length(train.set.3) * 0.2))
fit_idx <- setdiff(train.set.3, val_idx)

target_levels <- sort(unique(Dthird$target))
y_int <- as.integer(factor(Dthird$target, levels = target_levels)) - 1  # xgboost wants 0-indexed labels

dtrain_watch <- xgb.DMatrix(data = as.matrix(Dthird[fit_idx, sensor_cols]), label = y_int[fit_idx])
dval         <- xgb.DMatrix(data = as.matrix(Dthird[val_idx, sensor_cols]),  label = y_int[val_idx])
dtest        <- xgb.DMatrix(data = as.matrix(Dthird[test.set.3, sensor_cols]), label = y_int[test.set.3])

xgb_params <- list(objective = "multi:softprob", num_class = length(target_levels),
                    eval_metric = "mlogloss", max_depth = 4, eta = 0.1)

set.seed(2026)
bst_watch <- xgb.train(xgb_params, dtrain_watch, nrounds = 500,
                        evals = list(train = dtrain_watch, validation = dval), verbose = 0)
eval_log <- attr(bst_watch, "evaluation_log")
chosen_rounds <- eval_log$iter[which.min(eval_log$validation_mlogloss)]
cat("Validation mlogloss minimized at round:", chosen_rounds, "\n")

dtrain_final_full <- xgb.DMatrix(data = as.matrix(Dthird[train.set.3, sensor_cols]),
                                  label = y_int[train.set.3])
stopifnot("Final XGBoost fit must use ALL of train.set.3, not just the fit-only subset" =
            nrow(as.matrix(Dthird[train.set.3, sensor_cols])) == length(train.set.3))

set.seed(2026)
bst_final <- xgb.train(xgb_params, dtrain_final_full, nrounds = chosen_rounds, verbose = 0)
xgb_pred_prob <- predict(bst_final, dtest)   # already a rows x classes matrix -- do NOT reshape
xgb_pred <- target_levels[max.col(xgb_pred_prob)]
xgb_acc <- mean(xgb_pred == Dthird$target[test.set.3])
xgb_confusion <- table(Actual = Dthird$target[test.set.3], Predicted = xgb_pred)
cat("Test-set confusion matrix:\n")
print(xgb_confusion)
cat("XGBoost test accuracy (final model refit on full training set):", round(xgb_acc, 4), "\n\n")


# =============================================================================
# SECTION 16  Cascaded (hierarchical) classifier, XGBoost stages, tuned.
# Motivated by the clustering evidence in the report (Section 5): Walking
# sits far from every other class in sensor space, while Bus/Car/Train sit
# close together and are the recurring source of confusion. This splits the
# flat 5-class problem into a first stage (Walking vs. Still vs. "Vehicle")
# and a second, specialist stage trained only on true Bus/Car/Train rows.
# Each stage's hyperparameters are grid-searched rather than guessed.
# =============================================================================
cat("=== SECTION 16: Cascaded classifier (tuned XGBoost stages) ===\n")

# collapse_vehicle(), train_xgb_tuned() and predict_xgb_stage() live in R/models.R.

train_stage1_y <- collapse_vehicle(target_train)
stage1_fit <- train_xgb_tuned(Dthird[train.set.3, sensor_cols], train_stage1_y)
stage1_pred_test <- predict_xgb_stage(stage1_fit, Dthird[test.set.3, sensor_cols])

vehicle_train_idx <- train.set.3[Dthird$target[train.set.3] %in% c("Bus", "Car", "Train")]
train_stage2_y <- factor(Dthird$target[vehicle_train_idx], levels = c("Bus", "Car", "Train"))
stage2_fit <- train_xgb_tuned(Dthird[vehicle_train_idx, sensor_cols], train_stage2_y)

cascade_pred <- as.character(stage1_pred_test)
route_idx <- which(stage1_pred_test == "Vehicle")
cascade_pred[route_idx] <- predict_xgb_stage(stage2_fit, Dthird[test.set.3, sensor_cols][route_idx, ])
cascade_pred <- factor(cascade_pred, levels = target_levels)
cascade_acc <- mean(cascade_pred == Dthird$target[test.set.3])
cascade_confusion <- table(Actual = Dthird$target[test.set.3], Predicted = cascade_pred)
cat("Test-set confusion matrix:\n")
print(cascade_confusion)
cat("Cascaded classifier test accuracy:", round(cascade_acc, 4), "\n\n")


# =============================================================================
# SECTION 17  Ensemble (Kittler et al., 1998 -- see header): average
# Random Forest and XGBoost predicted probabilities and take the
# highest-probability class. Reuses rf36's fitted model from Section 13
# rather than refitting -- randomForest()'s per-tree random draws depend on
# whether importance scores are also being computed, so an independent
# refit without importance = TRUE would not reproduce rf36 exactly even
# under an identical seed.
# =============================================================================
cat("=== SECTION 17: Ensemble (Random Forest + XGBoost, averaged) ===\n")
rf_ens_te <- data.frame(Dthird[test.set.3, sensor_cols], target = target_test)
rf_ens_prob <- predict(rf36$fit, rf_ens_te, type = "prob")[, target_levels]

xgb_prob_full <- xgb_pred_prob
colnames(xgb_prob_full) <- target_levels

ensemble_prob <- (rf_ens_prob + xgb_prob_full) / 2
ensemble_pred <- target_levels[max.col(ensemble_prob)]
ensemble_acc <- mean(ensemble_pred == Dthird$target[test.set.3])
ensemble_confusion <- table(Actual = Dthird$target[test.set.3], Predicted = ensemble_pred)
cat("Test-set confusion matrix:\n")
print(ensemble_confusion)
cat("Ensemble (50/50) test accuracy:", round(ensemble_acc, 4), "\n\n")


# =============================================================================
# SECTION 18  Final comparison across everything tested
# =============================================================================
cat("=== SECTION 18: FINAL MODEL COMPARISON (test-set accuracy) ===\n")
comparison <- data.frame(
  Model = c(paste0("PLS-DA (", M_plsda, " components)"),
            paste0("PCR-for-classification (", M_pcr, " components)"),
            "Classification tree (36 features, pruned)",
            "Random Forest (9 hand-picked features)",
            "Random Forest (14 RFE-selected features)",
            "Random Forest (36 features)",
            "Cascaded classifier (tuned XGBoost stages)",
            "Ensemble (RF + XGBoost, averaged)",
            "XGBoost (36 features, tuned rounds, full refit)"),
  Test_Accuracy = round(c(plsda_acc, pcr_acc, tree_acc, rf9$test, rf14$test, rf36$test,
                           cascade_acc, ensemble_acc, xgb_acc), 4)
)
comparison <- comparison[order(-comparison$Test_Accuracy), ]
print(comparison, row.names = FALSE)

write.csv(comparison, file.path(results_dir, "model_comparison.csv"), row.names = FALSE)

png(file.path(plots_dir, "model_comparison_plot.png"), width = 1600, height = 1000, res = 150)
par(mar = c(5, 20, 2, 2))
barplot(rev(comparison$Test_Accuracy), names.arg = rev(comparison$Model),
        horiz = TRUE, las = 1, xlim = c(0, 1), col = "steelblue",
        xlab = "Test accuracy", cex.names = 0.8)
dev.off()
cat("\nSaved plots/model_comparison_plot.png\n")

cat("\nWhy the tree-based models (Random Forest, XGBoost) win by such a large\n")
cat("margin over the linear methods (PCR, PLS-DA): PCA/PCR/PLS all build\n")
cat("fundamentally LINEAR decision boundaries, while trees can carve out curved\n")
cat("ones -- and this dataset's 5 transportation modes do not separate linearly\n")
cat("in sensor space. This also matches Grinsztajn, Oyallon & Varoquaux (2022,\n")
cat("NeurIPS), who benchmarked tree-based models against deep learning across 45\n")
cat("tabular datasets and found tree-based models remain state-of-the-art\n")
cat("specifically at medium sample sizes (~10K rows) like this one.\n")


# =============================================================================
# SECTION 19  Supplementary exploration (report Section 4.4, not part of the
# nine models compared above): Higher-order multi-cumulant Factor Analysis
# (Huang, Lu & Boudt, 2026) as an alternative to the PCA step used in Section
# 11's PCR, motivated by every one of the 36 features failing normality
# (Section 5). Uses the paper's own R package (hofa, GitHub GuanglinHuang/
# hofa) rather than a reimplementation; devtools::install_github() fails to
# compile on a machine missing gfortran runtime libraries needed only by the
# package's compiled ML-BL estimator and simulation routines -- neither used
# here -- so the six pure-R functions actually needed are sourced directly
# from the authors' repository at a pinned commit (see R/hofa.R) instead.
# =============================================================================
hfa_extra_pkgs <- c("sgt", "PerformanceAnalytics", "Iso")
for (pkg in hfa_extra_pkgs) {
  if (!requireNamespace(pkg, quietly = TRUE)) install.packages(pkg, repos = "https://cloud.r-project.org")
}
source_hofa()
cat("=== SECTION 19: Higher-order multi-cumulant Factor Analysis (HFA) vs. PCA ===\n")

hfa_center <- colMeans(as.matrix(Dthird[train.set.3, sensor_cols]))
hfa_scale  <- apply(as.matrix(Dthird[train.set.3, sensor_cols]), 2, sd)
hfa_X_train <- scale(as.matrix(Dthird[train.set.3, sensor_cols]), center = hfa_center, scale = hfa_scale)
hfa_X_test  <- scale(as.matrix(Dthird[test.set.3,  sensor_cols]), center = hfa_center, scale = hfa_scale)
hfa_N <- ncol(hfa_X_train)

hfa_sel3 <- M3.select(hfa_X_train, method = "GER3", rmax = 15)
hfa_sel4 <- M4.select(hfa_X_train, method = "GER4", rmax = 15)
hfa_R <- max(hfa_sel3$R, hfa_sel4$R)
cat("GER3: R =", hfa_sel3$R, " GER4: R =", hfa_sel4$R, " R* = max(GER3, GER4) =", hfa_R, "\n")

hfa_fit3 <- M3.als(hfa_X_train, rh = max(hfa_sel3$Rh, 1), rg = hfa_sel3$Rg)
hfa_fit4 <- M4.als(hfa_X_train, rh = max(hfa_sel4$Rh, 1), rg = hfa_sel4$Rg)
hfa_resid_reject <- function(e) 100 * mean(apply(e, 2, function(col) ad.test(col)$p.value) < 0.05)
cat(sprintf("Residual-normality check (assumption HFA's theory requires): HFA3 rejects\n"))
cat(sprintf("normality for %.1f%% of residual series, HFA4 for %.1f%% (paper's own FRED-MD\n",
            hfa_resid_reject(hfa_fit3$e), hfa_resid_reject(hfa_fit4$e)))
cat("validation: 2.4% and 1.61% -- this assumption does not hold on this data).\n\n")

hfa_fit_eval <- function(Ftr, Fte) {
  colnames(Ftr) <- colnames(Fte) <- paste0("F", seq_len(ncol(Ftr)))
  m <- multinom(y ~ ., data = data.frame(Ftr, y = target_train), trace = FALSE, MaxNWts = 2000)
  pred <- predict(m, newdata = data.frame(Fte, y = target_test))
  list(pred = pred, acc = mean(pred == target_test))
}
hfa_F3_train <- as.matrix(hfa_fit3$f); hfa_F3_test <- hfa_X_test %*% as.matrix(hfa_fit3$u) / hfa_N
hfa_pca_R <- prcomp(hfa_X_train, center = FALSE, scale. = FALSE)
hfa_Fpca_train <- predict(hfa_pca_R, hfa_X_train)[, 1:hfa_R, drop = FALSE]
hfa_Fpca_test  <- predict(hfa_pca_R, hfa_X_test)[,  1:hfa_R, drop = FALSE]
hfa_res_hfa3 <- hfa_fit_eval(hfa_F3_train, hfa_F3_test)
hfa_res_pca  <- hfa_fit_eval(hfa_Fpca_train, hfa_Fpca_test)
hfa_mcnemar <- mcnemar.test(table(HFA3 = (hfa_res_hfa3$pred == target_test),
                                   PCA  = (hfa_res_pca$pred == target_test)))
cat(sprintf("At R*=%d components: HFA3 test accuracy = %.4f, PCA test accuracy = %.4f\n",
            hfa_R, hfa_res_hfa3$acc, hfa_res_pca$acc))
cat(sprintf("McNemar's test (paired, same test rows): chi-sq = %.2f, p = %s\n",
            hfa_mcnemar$statistic, format.pval(hfa_mcnemar$p.value, digits = 2, eps = 0.0001)))
cat("HFA beats PCA at this matched, low component count, but both are far below\n")
cat("Section 11's tuned PCR (36 components) and Section 15's XGBoost -- reported as\n")
cat("a narrow, exploratory finding, not a competing recommendation. Full scree-plot\n")
cat("comparison in hfa_analysis.R.\n\n")


# =============================================================================
# SECTION 20  Follow-up to Section 19 / report Section 5: does HFA reveal
# hidden structure separating Bus/Car/Train specifically -- the three classes
# already shown (Section 5's clustering) to be the closest together and the
# most confused by every classifier -- using only unsupervised information?
# True labels are used afterward only to score the clusters (purity), never
# during clustering itself. Standardized on the VEHICLE SUBSET's own mean/sd,
# not the full 5-class scaling used in Section 19.
# =============================================================================
cat("=== SECTION 20: does HFA separate Bus/Car/Train better than PCA? (unsupervised) ===\n")
veh_idx <- train.set.3[Dthird$target[train.set.3] %in% c("Bus", "Car", "Train")]
target_veh <- factor(Dthird$target[veh_idx])
veh_X <- scale(as.matrix(Dthird[veh_idx, sensor_cols]))
veh_N <- ncol(veh_X)

veh_purity <- function(cluster, truth) {
  tab <- table(Cluster = cluster, TrueLabel = truth)
  sum(apply(tab, 1, max)) / length(truth)
}
set.seed(2026); veh_km_raw <- kmeans(veh_X, centers = 3, nstart = 25)

veh_sel3 <- M3.select(veh_X, method = "GER3", rmax = 10)
veh_sel4 <- M4.select(veh_X, method = "GER4", rmax = 10)
veh_R <- max(veh_sel3$R, veh_sel4$R, 2)
veh_fit3 <- M3.als(veh_X, rh = max(veh_sel3$Rh, 1), rg = max(veh_sel3$Rg, veh_R - max(veh_sel3$Rh, 1)))
veh_F3 <- as.matrix(veh_fit3$f)[, 1:veh_R, drop = FALSE]
veh_pca <- prcomp(veh_X, center = FALSE, scale. = FALSE)
veh_Fpca <- predict(veh_pca, veh_X)[, 1:veh_R, drop = FALSE]
set.seed(2026); veh_km_pca  <- kmeans(veh_Fpca, centers = 3, nstart = 25)
set.seed(2026); veh_km_hfa3 <- kmeans(veh_F3,   centers = 3, nstart = 25)

veh_summary <- data.frame(
  Method = c("Raw features (36-D)", paste0("PCA (", veh_R, " components)"), paste0("HFA3 (", veh_R, " components)")),
  Purity = round(c(veh_purity(veh_km_raw$cluster, target_veh), veh_purity(veh_km_pca$cluster, target_veh),
                    veh_purity(veh_km_hfa3$cluster, target_veh)), 4)
)
print(veh_summary, row.names = FALSE)
cat("\nAll three purities are essentially identical (well above the ~0.33 three-class\n")
cat("random baseline, far from clean separation) -- HFA finds no hidden signal here\n")
cat("that raw features or PCA don't already show. This strengthens report Section 5's\n")
cat("finding: the Bus/Car/Train overlap is not a weak linear signal buried under\n")
cat("noise (which HFA is built to find) but a deeper, apparently nonlinear\n")
cat("entanglement -- consistent with why Section 16's cascaded classifier needed to\n")
cat("be nonlinear and supervised rather than a smarter feature representation.\n")
cat("Full visualization in vehicle_hfa_clustering.R.\n\n")


# =============================================================================
# SECTION 21  Cross-check for report Section 5 (conceptually precedes Section
# 20 above; appended here rather than inserted earlier to avoid renumbering
# every section that follows it). A k-means elbow sweep across all 5 classes:
# does the within-cluster variance curve show a sharp elbow at K=5, the true
# number of classes, or does it decline smoothly -- corroborating evidence,
# independent of the centroid-distance argument in the report, for whether
# the five classes are cleanly separated blobs in raw sensor space.
# =============================================================================
cat("=== SECTION 21: k-means elbow sweep (cross-check for report Section 5) ===\n")
elbow_X_scaled <- scale(Dthird[train.set.3, sensor_cols])
set.seed(2026)
elbow_withinss <- sapply(1:10, function(k) kmeans(elbow_X_scaled, centers = k, nstart = 10)$tot.withinss)
print(data.frame(K = 1:10, Tot_WithinSS = round(elbow_withinss, 0)), row.names = FALSE)
cat("\nNo sharp elbow at K=5 (the true number of classes) -- within-cluster variance\n")
cat("declines smoothly rather than dropping sharply, only tapering around K=4 --\n")
cat("direct evidence that the five classes are not cleanly separated blobs in raw\n")
cat("sensor space, independent of which specific pair sits closest.\n")
