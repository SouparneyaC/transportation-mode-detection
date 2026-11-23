# 0001. One fixed 80/20 split and seed for every model

**Status:** accepted

## Context
Nine models and six feature-selection methods are compared. If each used its own random split, differences of a point or two could come from the split, not the method.

## Decision
One split, `set.seed(2026)`, 80% train and 20% test, written once in `R/data.R` and used by every script and the report. Hyperparameters are tuned on a validation split taken from the training rows only; the test rows are scored once per model.

## Consequences
- Models are directly comparable. A test pins the split (`tests/testthat/test-data.R`).
- One split gives no estimate of variance. Gaps of a few tenths of a point, such as XGBoost 97.29% against the ensemble 97.2%, are not distinguishable.
- The data has no subject identifier, so a subject-wise split was not possible. Rows from one recording session can land on both sides, which may inflate accuracy.
