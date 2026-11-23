# =============================================================================
# Exploratory check: what distribution does each D3 feature follow?
# Adapts the fitdistrplus approach from
# https://stackoverflow.com/questions/50991870 to the 36 sensor columns.
#
# shapiro.test() caps out at n = 5000 and D3 has 5893 rows, so normality is
# tested with nortest::ad.test() (Anderson-Darling) instead -- same null
# hypothesis (data IS normal), no sample-size restriction.
# =============================================================================
required_packages <- c("fitdistrplus", "nortest", "e1071")
for (pkg in required_packages) {
  if (!requireNamespace(pkg, quietly = TRUE)) {
    install.packages(pkg, repos = "https://cloud.r-project.org")
  }
}
suppressPackageStartupMessages({
  library(fitdistrplus)
  library(nortest)
  library(e1071)
})

plots_dir <- "plots"
if (!dir.exists(plots_dir)) dir.create(plots_dir)

for (f in list.files("R", pattern = "\\.R$", full.names = TRUE)) source(f)
Dthird <- load_tmd("data")
sensor_cols <- tmd_sensor_cols(Dthird)

# ---- Part 1: systematic screen across all 36 features ---------------------
# Skewness/kurtosis flag *how* non-normal a feature looks; the AD test gives
# a formal p-value for the same normal-vs-not-normal question shapiro.test
# answers in the SO post.
screen <- data.frame(
  feature   = sensor_cols,
  min       = sapply(sensor_cols, function(f) min(Dthird[[f]])),
  max       = sapply(sensor_cols, function(f) max(Dthird[[f]])),
  skewness  = sapply(sensor_cols, function(f) e1071::skewness(Dthird[[f]])),
  kurtosis  = sapply(sensor_cols, function(f) e1071::kurtosis(Dthird[[f]])),
  ad_stat   = sapply(sensor_cols, function(f) ad.test(Dthird[[f]])$statistic),
  ad_pvalue = sapply(sensor_cols, function(f) ad.test(Dthird[[f]])$p.value)
)
screen <- screen[order(-screen$ad_stat), ]
rownames(screen) <- NULL

cat("=== Anderson-Darling normality test, all 36 features (worst fit to normal first) ===\n")
print(screen, digits = 4)
cat("\nFeatures with AD p-value > 0.05 (fail to reject normality):",
    sum(screen$ad_pvalue > 0.05), "of 36\n\n")

# ---- Part 1b: Shapiro-Wilk, exactly as in the SO answer, on a random
# 5000-row subsample (shapiro.test's hard cap; D3's own 5893 rows exceed it).
# Run as a cross-check against the Anderson-Darling result above, not a
# replacement for it -- a subsample discards ~15% of the data.
set.seed(2026)
shapiro_idx <- sample(nrow(Dthird), 5000)
screen$shapiro_W <- sapply(screen$feature, function(f) shapiro.test(Dthird[[f]][shapiro_idx])$statistic)
screen$shapiro_pvalue <- sapply(screen$feature, function(f) shapiro.test(Dthird[[f]][shapiro_idx])$p.value)

cat("=== Shapiro-Wilk normality test, same 36 features, random 5000-row subsample ===\n")
print(screen[, c("feature", "ad_pvalue", "shapiro_W", "shapiro_pvalue")], digits = 4)
cat("\nFeatures with Shapiro p-value > 0.05 (fail to reject normality):",
    sum(screen$shapiro_pvalue > 0.05), "of 36\n\n")

# ---- Part 2: full fitdistrplus treatment on the 5 top-importance features -
# (sound.std, accelerometer.mean, sound.mean, accelerometer.std, sound.min --
# the top 5 by Random Forest MeanDecreaseAccuracy, report Table 8 / script
# Section 12). Candidate distributions mirror the SO answer (normal, uniform)
# plus logistic (heavier-tailed alternative) always; lognormal/exponential/
# gamma only when the feature is strictly positive, since those distributions
# aren't defined for negative values.
key_features <- c("sound.std", "android.sensor.accelerometer.mean",
                   "sound.mean", "android.sensor.accelerometer.std", "sound.min")
key_features <- intersect(key_features, sensor_cols)

for (f in key_features) {
  x <- Dthird[[f]]
  cat("\n=== ", f, " (n = ", length(x), ", range [", round(min(x), 3), ", ",
      round(max(x), 3), "]) ===\n", sep = "")

  fits <- list(norm = fitdist(x, "norm"),
               unif = fitdist(x, "unif"),
               logis = fitdist(x, "logis"))
  labels <- c("Normal", "Uniform", "Logistic")

  if (min(x) > 0) {
    fits$lnorm <- fitdist(x, "lnorm")
    fits$gamma <- fitdist(x, "gamma")
    labels <- c(labels, "Lognormal", "Gamma")
  }

  aic_vec <- sapply(fits, function(fo) fo$aic)
  names(aic_vec) <- labels
  cat("AIC by candidate distribution (lower = better fit):\n")
  print(sort(aic_vec))

  cat("Anderson-Darling normality test: A =", round(ad.test(x)$statistic, 3),
      ", p-value =", format.pval(ad.test(x)$p.value), "\n")
  cat("KS test vs. best-AIC candidate:\n")
  best_fit <- fits[[names(which.min(sapply(fits, function(fo) fo$aic)))]]
  ks_result <- do.call(ks.test, c(list(x, paste0("p", best_fit$distname)),
                                   as.list(best_fit$estimate)))
  print(ks_result)

  png(file.path(plots_dir, paste0("distcheck_", gsub("[^A-Za-z0-9]", "_", f), ".png")),
      width = 900, height = 900, res = 120)
  par(mfrow = c(2, 2))
  denscomp(fits, legendtext = labels, main = paste("Density:", f))
  qqcomp(fits, legendtext = labels, main = paste("Q-Q:", f))
  cdfcomp(fits, legendtext = labels, main = paste("CDF:", f))
  ppcomp(fits, legendtext = labels, main = paste("P-P:", f))
  dev.off()
  cat("Saved plots/distcheck_", gsub("[^A-Za-z0-9]", "_", f), ".png\n", sep = "")
}
