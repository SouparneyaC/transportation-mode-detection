# Load the shared helpers. tests run from the repository root or from tests/testthat.
root <- if (file.exists("R/data.R")) "." else "../.."
for (f in list.files(file.path(root, "R"), pattern = "\\.R$", full.names = TRUE)) source(f)
results_path <- function(name) file.path(root, "results", name)

# A small synthetic stand-in for the TMD file: right shape, no real data.
make_fake_tmd <- function(n = 50, seed = 1) {
  set.seed(seed)
  feats <- as.data.frame(matrix(rnorm(n * TMD_N_FEATURES), nrow = n))
  colnames(feats) <- paste0("sensor", seq_len(TMD_N_FEATURES))
  cbind(time = seq_len(n), feats, target = rep(TMD_CLASSES, length.out = n))
}
