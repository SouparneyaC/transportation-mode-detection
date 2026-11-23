# 0005. Fetch the `hofa` code at a pinned commit, do not copy it in

**Status:** accepted (replaces an earlier copy of the files in the repository)

## Context
Higher-order multi-cumulant factor analysis (Huang, Lu & Boudt, 2026) was tested as an alternative to PCA. The authors' R package, `hofa`, is GPL-2. Installing it fails on some machines because its compiled estimators need Fortran libraries, but the six functions used here are pure R. The first version of this project copied those six files into the repository.

## Decision
Download the six files from the authors' repository at commit `493645e` into `.cache/` the first time they are needed (`R/hofa.R`), and do not commit them.

## Consequences
- The repository contains no GPL-2 code, so its own licence stays MIT.
- The first run of the factor-analysis scripts needs network access, and depends on the authors' repository staying available at that commit.
- The method's assumption (Gaussian residuals) fails on 100% of the features here, so the result is reported as descriptive, not as backed by the paper's theory.
