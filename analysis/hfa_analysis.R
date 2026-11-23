# =============================================================================
# Exploratory extension: Higher-order multi-cumulant Factor Analysis (HFA)
# as an alternative to PCA for Research Question 2 (Section 4.1.3 PCR).
#
# Huang, G., Lu, W., & Boudt, K. (2026). Estimation of Factors Using
# Higher-Order Multi-Cumulants in Weak Factor Models. Journal of Business
# & Economic Statistics. https://doi.org/10.1080/07350015.2026.2671240
#
# Motivation (see distribution_check.R): all 36 D3 features fail every
# normality test we ran. HFA is built specifically for this situation --
# it extracts factors from a higher-order cumulant matrix (which captures
# skewness/kurtosis structure) instead of the covariance matrix PCA uses,
# and is designed to detect factors that are "weak" (a small share of
# total variance) but genuinely non-Gaussian -- exactly the profile of
# several D3 features (e.g. sound.std, skewness 4.36).
#
# We follow the paper's own empirical template (Section 7, their FRED-MD
# application) as closely as our setting allows:
#   1. scree comparison: PCA vs HFA3 (3rd-order) vs HFA4 (4th-order)
#   2. select the number of factors via their GER estimator (order 3 and 4,
#      R = max of the two, exactly as in their footnote 2)
#   3. validate their required assumption -- Gaussian idiosyncratic errors
#      -- on OUR residuals, the same check they ran on FRED-MD
#   4. estimate factors/loadings via their M3.als / M4.als
#   5. compare classification accuracy against PCA-based components with a
#      paired significance test (McNemar's), playing the same role as their
#      Diebold-Mariano forecast comparison
#
# One structural caveat, stated once here rather than repeated below: their
# asymptotic theory assumes genuine (N,T) panel/time-series structure. Our
# "T" is 4,714 independent 5-second windows, not literally sequential time
# periods sharing a common temporal factor. The computation carries over
# unchanged (it only needs a T x N matrix); their consistency proofs are not
# being claimed to apply here. This mirrors how Section 8 already borrows
# Guyon et al.'s RFE procedure outside its original small-n setting.
#
# Package note: devtools::install_github("GuanglinHuang/hofa") fails to
# compile on this machine (missing gfortran runtime libraries needed only by
# the package's compiled ML-BL estimator and its Monte Carlo simulation
# routines -- neither of which we use). The six functions we call (M2.pca,
# M3.select, M3.als, M4.select, M4.als, and their shared helpers in
# functions.R) are pure R with no compiled dependency, so they are sourced
# directly from the authors' repository at a pinned commit (fetched by
# R/hofa.R into .cache/, not redistributed here) instead of installing the package.
# =============================================================================
required_packages <- c("nnet", "sgt", "PerformanceAnalytics", "Iso", "nortest")
for (pkg in required_packages) {
  if (!requireNamespace(pkg, quietly = TRUE)) {
    install.packages(pkg, repos = "https://cloud.r-project.org")
  }
}
suppressPackageStartupMessages({
  library(nnet)
  library(nortest)
})
for (f in list.files("R", pattern = "\\.R$", full.names = TRUE)) source(f)
source_hofa()

plots_dir <- "plots"
if (!dir.exists(plots_dir)) dir.create(plots_dir)

Dthird <- load_tmd("data")
sensor_cols <- tmd_sensor_cols(Dthird)

split <- split_train_test(nrow(Dthird))
train.set.3 <- split$train
test.set.3  <- split$test
target_train <- factor(Dthird$target[train.set.3])
target_test  <- factor(Dthird$target[test.set.3], levels = levels(target_train))

# Standardized on TRAINING data only; the identical center/scale is then
# applied to the test matrix -- same no-leakage discipline as the PCA/PCR
# section of the main script (prcomp + predict with the training rotation).
X_train_raw <- as.matrix(Dthird[train.set.3, sensor_cols])
X_test_raw  <- as.matrix(Dthird[test.set.3,  sensor_cols])
train_center <- colMeans(X_train_raw)
train_scale  <- apply(X_train_raw, 2, sd)
X_train <- scale(X_train_raw, center = train_center, scale = train_scale)
X_test  <- scale(X_test_raw,  center = train_center, scale = train_scale)
N <- ncol(X_train); Tn <- nrow(X_train)

RMAX <- 15


# ---- Step 1-2: factor-count selection (GER3 / GER4) + scree comparison ----
cat("=== HFA Step 1: factor-count selection (GER estimator, order 3 and 4) ===\n")
sel3 <- M3.select(X_train, method = "GER3", rmax = RMAX)
sel4 <- M4.select(X_train, method = "GER4", rmax = RMAX)
cat("GER3: R =", sel3$R, "(", sel3$Rh, "non-Gaussian +", sel3$Rg, "Gaussian )\n")
cat("GER4: R =", sel4$R, "(", sel4$Rh, "non-Gaussian +", sel4$Rg, "Gaussian )\n")
R_star <- max(sel3$R, sel4$R)
cat("R* = max(GER3, GER4) =", R_star, "-- following the paper's footnote 2 rule,\n")
cat("used to avoid GER3 underestimating R when factors are symmetric.\n\n")

pca_eig <- eigen(cov(X_train))$values
png(file.path(plots_dir, "hfa_scree_comparison.png"), width = 1400, height = 900, res = 150)
par(mfrow = c(1, 3))
plot(1:RMAX, pca_eig[1:RMAX], type = "b", pch = 16, xlab = "Component", ylab = "Eigenvalue", main = "PCA (covariance)")
plot(1:RMAX, sel3$eigenvalues[1:RMAX], type = "b", pch = 16, col = "darkorange", xlab = "Component", ylab = "Singular value", main = "HFA3 (3rd-order cumulant)")
plot(1:RMAX, sel4$eigenvalues[1:RMAX], type = "b", pch = 16, col = "darkred", xlab = "Component", ylab = "Singular value", main = "HFA4 (4th-order cumulant)")
dev.off()
cat("Saved plots/hfa_scree_comparison.png\n\n")


# ---- Step 3: estimate factors/loadings, validate the Gaussian-error
# assumption their theory requires (their Section 7 diagnostic, applied to
# our residuals: extract R_star factors, test what's left over for
# normality; report decay rate rho of the residual covariance spectrum). --
cat("=== HFA Step 2: estimate factors (M3.als / M4.als) ===\n")
fit3 <- M3.als(X_train, rh = max(sel3$Rh, 1), rg = sel3$Rg)
fit4 <- M4.als(X_train, rh = max(sel4$Rh, 1), rg = sel4$Rg)
cat("HFA3 factors:", ncol(as.matrix(fit3$f)), " HFA4 factors:", ncol(as.matrix(fit4$f)), "\n\n")

cat("=== HFA Step 3: validating the Gaussian-idiosyncratic-error assumption ===\n")
resid_normality <- function(e) {
  pvals <- apply(e, 2, function(col) ad.test(col)$p.value)
  mean(pvals < 0.05)
}
reject_rate3 <- resid_normality(fit3$e)
reject_rate4 <- resid_normality(fit4$e)
cat(sprintf("After extracting HFA3 factors: reject normality (AD test, alpha=0.05) for %.1f%% of the 36 residual series\n", 100 * reject_rate3))
cat(sprintf("After extracting HFA4 factors: reject normality (AD test, alpha=0.05) for %.1f%% of the 36 residual series\n", 100 * reject_rate4))
cat("(paper's own FRED-MD check: 2.4%% and 1.61%% respectively -- their assumption\n")
cat("held almost exactly. Ours is a direct empirical test of whether the same\n")
cat("assumption is remotely plausible for this dataset, not assumed.)\n\n")

decay_rate <- function(e) {
  ev <- sort(eigen(cov(e))$values, decreasing = TRUE)
  ev <- ev[ev > 0]
  j <- seq_along(ev)
  fit <- lm(log(ev) ~ log(j))
  -coef(fit)[2]
}
cat("Decay rate rho of residual covariance spectrum (paper's Remark 3.1 diagnostic):\n")
cat("  HFA3: rho =", round(decay_rate(fit3$e), 3), "  HFA4: rho =", round(decay_rate(fit4$e), 3), "\n")
cat("  (paper's FRED-MD values: 0.664 and 0.924)\n\n")


# ---- Step 4: HFA-based classification vs. PCA-based classification on the
# SAME number of components, evaluated on the identical held-out test set.
# Test-set factor scores are computed with the training-estimated loadings
# only (F_test = X_test %*% U / N), the out-of-sample formula the paper
# itself uses (Section 4.1, F-hat = X * Lambda-hat / N) -- never refit.
# ---------------------------------------------------------------------------
cat("=== HFA Step 4: classification accuracy, HFA-based vs. PCA-based components ===\n")
fit_and_eval <- function(F_train, F_test, label) {
  colnames(F_train) <- colnames(F_test) <- paste0("F", seq_len(ncol(F_train)))
  df_tr <- data.frame(F_train, y = target_train)
  df_te <- data.frame(F_test,  y = target_test)
  m <- multinom(y ~ ., data = df_tr, trace = FALSE, MaxNWts = 2000)
  pred <- predict(m, newdata = df_te)
  acc <- mean(pred == df_te$y)
  cat(sprintf("%-28s (%d components): test accuracy = %.4f\n", label, ncol(F_train), acc))
  invisible(list(pred = pred, acc = acc))
}

F3_train <- as.matrix(fit3$f); F3_test <- X_test %*% as.matrix(fit3$u) / N
F4_train <- as.matrix(fit4$f); F4_test <- X_test %*% as.matrix(fit4$u) / N

pca_fit_R <- prcomp(X_train, center = FALSE, scale. = FALSE)  # already standardized above
Fpca_train_R <- predict(pca_fit_R, X_train)[, 1:R_star, drop = FALSE]
Fpca_test_R  <- predict(pca_fit_R, X_test)[,  1:R_star, drop = FALSE]

res_hfa3 <- fit_and_eval(F3_train, F3_test, "HFA3")
res_hfa4 <- fit_and_eval(F4_train, F4_test, "HFA4")
res_pca_matched <- fit_and_eval(Fpca_train_R, Fpca_test_R, paste0("PCA (", R_star, " components, matched)"))

cat("\nFor context, the report's tuned PCR baseline (Section 4.1.3, M chosen by CV) is\n")
cat("reported separately in final_project_analysis.R Section 10.\n\n")

cat("McNemar's test, HFA3 vs. matched-PCA (paired on the identical test rows --\n")
cat("same role as the paper's Diebold-Mariano test for comparing two prediction\n")
cat("methods on the same held-out data):\n")
mcnemar_tab <- table(HFA3_correct = (res_hfa3$pred == target_test),
                      PCA_correct  = (res_pca_matched$pred == target_test))
print(mcnemar_tab)
print(mcnemar.test(mcnemar_tab))
