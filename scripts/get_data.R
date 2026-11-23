# Checks that the TMD D3 file is in data/ and is the exact file the results were
# produced with. The data is not redistributed here (see docs/data.md), so if it
# is missing this prints where to get it.
#
# Usage, from the repository root: Rscript scripts/get_data.R

source("R/data.R")

EXPECTED_SHA256 <- "3ceeca54dd0f795eda7ada4a181f903248cbd65e81ebb434409458947f241382"
EXPECTED_ROWS <- 5893L

path <- file.path("data", TMD_FILE)

if (!file.exists(path)) {
  cat("Missing:", path, "\n\n")
  cat("Get the Transportation Mode Detection (US-TMD) dataset, 5-second window,\n")
  cat("version D3 (36 features), and save it as:\n  ", path, "\n\n")
  cat("Sources, see docs/data.md:\n")
  cat("  - Project page: cs.unibo.it/projects/us-tm2017 (University of Bologna)\n")
  cat("  - Code and download script: github.com/vlomonaco/US-TransportationMode\n")
  cat("  - Kaggle copy of the dataset used for the course\n")
  quit(status = 1)
}

sha <- unname(tools::sha256sum(path))
d <- load_tmd("data")   # also validates the shape

cat("Rows:", nrow(d), " Sensor columns:", length(tmd_sensor_cols(d)), "\n")
cat("Classes:", paste(sort(unique(d$target)), collapse = ", "), "\n")
cat("SHA-256:", sha, "\n")

if (nrow(d) != EXPECTED_ROWS || !identical(sha, EXPECTED_SHA256)) {
  cat("\nWARNING: this is not the file the published results were produced with.\n")
  cat("Results may differ from results/ and the report.\n")
  quit(status = 2)
}
cat("\nOK: matches the file used for the published results.\n")
