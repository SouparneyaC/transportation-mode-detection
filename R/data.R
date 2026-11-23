# Data loading and the train/test split shared by every script and the report.
# Keeping this in one place means the five places that used to repeat it
# cannot drift apart: every model is scored on the same rows.

TMD_FILE <- "dataset_5secondWindow[3].csv"
TMD_CLASSES <- c("Bus", "Car", "Still", "Train", "Walking")
TMD_N_FEATURES <- 36L

#' Check that a data frame has the shape of the TMD D3 file: a `time` column,
#' 36 numeric sensor columns and a `target` column holding the five modes.
validate_tmd <- function(d) {
  stopifnot(is.data.frame(d))
  if (!all(c("time", "target") %in% colnames(d))) {
    stop("Expected columns 'time' and 'target' in the TMD file.")
  }
  sensor_cols <- setdiff(colnames(d), c("time", "target"))
  if (length(sensor_cols) != TMD_N_FEATURES) {
    stop("Expected ", TMD_N_FEATURES, " sensor columns, found ", length(sensor_cols), ".")
  }
  if (!all(vapply(d[sensor_cols], is.numeric, logical(1)))) {
    stop("All sensor columns must be numeric.")
  }
  unknown <- setdiff(unique(d$target), TMD_CLASSES)
  if (length(unknown) > 0) {
    stop("Unexpected target values: ", paste(unknown, collapse = ", "))
  }
  invisible(d)
}

#' Read the D3 file (all 36 features) from `data_dir` and validate it.
#' The data is not stored in this repository: see docs/data.md and
#' scripts/get_data.R.
load_tmd <- function(data_dir = "data", file = TMD_FILE) {
  path <- file.path(data_dir, file)
  if (!file.exists(path)) {
    stop("Cannot find '", path, "'. Run scripts/get_data.R, or see docs/data.md.\n",
         "Working directory: ", getwd())
  }
  d <- utils::read.csv(path, header = TRUE)
  validate_tmd(d)
  d
}

#' The 36 sensor feature names of a TMD data frame.
tmd_sensor_cols <- function(d) setdiff(colnames(d), c("time", "target"))

#' The single 80/20 split used for every model in the project.
#' Returns row indices; the test indices are the complement, in order.
split_train_test <- function(n, seed = 2026L, frac = 0.8) {
  set.seed(seed)
  train <- sample(seq_len(n), round(n * frac))
  list(train = train, test = setdiff(seq_len(n), train))
}
