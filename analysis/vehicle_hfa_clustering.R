# =============================================================================
# Follow-up to hfa_analysis.R / report Section 5: can HFA find structure that
# separates Bus/Car/Train specifically -- the three classes Section 5 already
# showed are geometrically closest together (Bus-Train centroid distance
# 1.56, vs. 5.86-7.02 for Walking to anything) -- using ONLY unsupervised
# information? True labels are used afterward, only to SCORE the clusters
# (purity), never during clustering itself.
#
# Same comparison as hfa_analysis.R (raw features vs. PCA vs. HFA3/HFA4), but
# (a) restricted to the Bus/Car/Train rows only, and (b) standardized on THAT
# subset's own mean/sd -- the point being that whatever separates these three
# classes is a small, possibly non-Gaussian signal that is likely swamped by
# the much larger Walking/Still variance when all 5 classes are pooled
# together (as they are in hfa_analysis.R and the report's Section 3.2.2 PCA).
# =============================================================================
required_packages <- c("sgt", "PerformanceAnalytics", "Iso")
for (pkg in required_packages) {
  if (!requireNamespace(pkg, quietly = TRUE)) install.packages(pkg, repos = "https://cloud.r-project.org")
}
for (f in list.files("R", pattern = "\\.R$", full.names = TRUE)) source(f)
source_hofa()
plots_dir <- "plots"
if (!dir.exists(plots_dir)) dir.create(plots_dir)

Dthird <- load_tmd("data")
sensor_cols <- tmd_sensor_cols(Dthird)

train.set.3 <- split_train_test(nrow(Dthird))$train

# ---- subset to the three vehicle classes, training rows only (matches the
# convention used in clustering_exploration.R / report Section 5) ----------
veh_idx <- train.set.3[Dthird$target[train.set.3] %in% c("Bus", "Car", "Train")]
target_veh <- factor(Dthird$target[veh_idx])
cat("Vehicle subset: n =", length(veh_idx), "  class counts:\n")
print(table(target_veh))
cat("\n")

X_veh_raw <- as.matrix(Dthird[veh_idx, sensor_cols])
X_veh <- scale(X_veh_raw)  # standardized on the VEHICLE SUBSET's own mean/sd
N <- ncol(X_veh); Tn <- nrow(X_veh)

purity <- cluster_purity   # defined in R/models.R

# ---- baseline: k-means directly on the 36 raw standardized features ------
cat("=== Baseline: k-means (k=3) on raw standardized features ===\n")
set.seed(2026)
km_raw <- kmeans(X_veh, centers = 3, nstart = 25)
tab_raw <- table(Cluster = km_raw$cluster, TrueLabel = target_veh)
print(tab_raw)
cat("Purity:", round(purity(km_raw$cluster, target_veh), 4), "\n\n")

# ---- factor-count selection on the VEHICLE-ONLY subset (may differ from
# hfa_analysis.R's R*=2, which was estimated on all 5 classes pooled) ------
cat("=== Factor-count selection (GER3 / GER4) on the vehicle-only subset ===\n")
sel3 <- M3.select(X_veh, method = "GER3", rmax = 10)
sel4 <- M4.select(X_veh, method = "GER4", rmax = 10)
cat("GER3: R =", sel3$R, "(", sel3$Rh, "non-Gaussian +", sel3$Rg, "Gaussian )\n")
cat("GER4: R =", sel4$R, "(", sel4$Rh, "non-Gaussian +", sel4$Rg, "Gaussian )\n")
R_star <- max(sel3$R, sel4$R, 2)  # floor of 2 so a 2-D scatterplot is always possible
cat("R* (floored at 2 for visualization) =", R_star, "\n\n")

fit3 <- M3.als(X_veh, rh = max(sel3$Rh, 1), rg = max(sel3$Rg, R_star - max(sel3$Rh, 1)))
fit4 <- M4.als(X_veh, rh = max(sel4$Rh, 1), rg = max(sel4$Rg, R_star - max(sel4$Rh, 1)))
F3 <- as.matrix(fit3$f)[, 1:R_star, drop = FALSE]
F4 <- as.matrix(fit4$f)[, 1:R_star, drop = FALSE]

pca_veh <- prcomp(X_veh, center = FALSE, scale. = FALSE)
Fpca <- predict(pca_veh, X_veh)[, 1:R_star, drop = FALSE]

cat("=== k-means (k=3) on", R_star, "components -- PCA vs. HFA3 vs. HFA4 ===\n")
set.seed(2026); km_pca <- kmeans(Fpca, centers = 3, nstart = 25)
set.seed(2026); km_hfa3 <- kmeans(F3,   centers = 3, nstart = 25)
set.seed(2026); km_hfa4 <- kmeans(F4,   centers = 3, nstart = 25)

cat("\n-- PCA --\n"); print(table(Cluster = km_pca$cluster, TrueLabel = target_veh))
cat("Purity:", round(purity(km_pca$cluster, target_veh), 4), "\n")
cat("\n-- HFA3 --\n"); print(table(Cluster = km_hfa3$cluster, TrueLabel = target_veh))
cat("Purity:", round(purity(km_hfa3$cluster, target_veh), 4), "\n")
cat("\n-- HFA4 --\n"); print(table(Cluster = km_hfa4$cluster, TrueLabel = target_veh))
cat("Purity:", round(purity(km_hfa4$cluster, target_veh), 4), "\n\n")

summary_table <- data.frame(
  Method = c("Raw features (36-D)", paste0("PCA (", R_star, " components)"),
             paste0("HFA3 (", R_star, " components)"), paste0("HFA4 (", R_star, " components)")),
  Purity = round(c(purity(km_raw$cluster, target_veh), purity(km_pca$cluster, target_veh),
                    purity(km_hfa3$cluster, target_veh), purity(km_hfa4$cluster, target_veh)), 4)
)
if (!dir.exists("results")) dir.create("results")
write.csv(summary_table, "results/clustering_purity.csv", row.names = FALSE)
cat("=== Summary (random 3-way baseline purity ~ 0.33-0.4, class sizes are uneven) ===\n")
print(summary_table, row.names = FALSE)
cat("\n")

# ---- visualize: first 2 dims of each representation, colored by TRUE label
png(file.path(plots_dir, "vehicle_hfa_clustering.png"), width = 1600, height = 550, res = 130)
par(mfrow = c(1, 3))
cols <- c(Bus = "firebrick", Car = "steelblue", Train = "darkgreen")[as.character(target_veh)]
plot(Fpca[, 1], Fpca[, 2], col = cols, pch = 16, cex = 0.5, main = "PCA (components 1-2)", xlab = "PC1", ylab = "PC2")
plot(F3[, 1], F3[, 2], col = cols, pch = 16, cex = 0.5, main = "HFA3 (factors 1-2)", xlab = "F1", ylab = "F2")
plot(F4[, 1], F4[, 2], col = cols, pch = 16, cex = 0.5, main = "HFA4 (factors 1-2)", xlab = "F1", ylab = "F2")
legend("topright", legend = names(table(target_veh)), col = c("firebrick", "steelblue", "darkgreen"), pch = 16, cex = 0.7)
dev.off()
cat("Saved plots/vehicle_hfa_clustering.png\n")
