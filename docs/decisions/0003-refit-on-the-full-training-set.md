# 0003. Refit the final model on every training row

**Status:** accepted. Follows from [the refit postmortem](../postmortems/xgboost-refit-bug.md).

## Context
XGBoost's number of boosting rounds is chosen on a validation split taken from the training rows. Three scripts then scored a model fit only on the rows left after that split, understating its accuracy (95.93% against 97.29%).

## Decision
Validation data may pick a hyperparameter and nothing else. The scored model is refit on all training rows at the chosen round count, the two data sets have different variable names (`dtrain_watch` and `dtrain_final_full`), and `assert_full_refit()` stops the run if the row counts differ.

## Consequences
- The corrected XGBoost number is 97.29%, and a conclusion about the 14-feature subset had to be retracted (see the postmortem).
- The tuned stages of the cascaded classifier already did this and needed no change.
- The rule is enforced in code and tested, not left to memory.
