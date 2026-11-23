# The six pure-R functions we use from Huang, Lu & Boudt's `hofa` package.
# The package is GPL-2 and its compiled code does not build on every machine,
# so the files are fetched at a pinned commit into .cache/ (not committed)
# instead of being copied into this repository.

HOFA_COMMIT <- "493645e"
HOFA_FILES <- c("functions.R", "M2.pca.R", "M3.select.R", "M3.als.R", "M4.select.R", "M4.als.R")

hofa_url <- function(file, commit = HOFA_COMMIT) {
  paste0("https://raw.githubusercontent.com/GuanglinHuang/hofa/", commit, "/R/", file)
}

#' Download the six files into `dest` unless they are already there.
fetch_hofa <- function(dest = file.path(".cache", "hofa"), commit = HOFA_COMMIT) {
  dir.create(dest, recursive = TRUE, showWarnings = FALSE)
  for (f in HOFA_FILES) {
    target <- file.path(dest, f)
    if (!file.exists(target)) {
      utils::download.file(hofa_url(f, commit), target, quiet = TRUE, mode = "wb")
    }
  }
  invisible(dest)
}

#' Fetch (if needed) and source the six files into the calling environment.
source_hofa <- function(dest = file.path(".cache", "hofa"), commit = HOFA_COMMIT, envir = parent.frame()) {
  fetch_hofa(dest, commit)
  for (f in HOFA_FILES) source(file.path(dest, f), local = envir)
  invisible(dest)
}
