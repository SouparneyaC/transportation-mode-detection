# Postmortem: XGBoost scored on a partial training set

## Summary
Three XGBoost scripts chose the number of boosting rounds on a validation split, then trained the final model only on the rows left after that split. Their accuracy, 95.93%, looked plausible and was cited throughout the project as the XGBoost benchmark. Refitting on all training rows gives 97.29%.

## How it was found
A fourth script, an ensemble of random forest and XGBoost, was written fresh and its XGBoost block was slightly different. Its number disagreed with the cited benchmark. Instead of assuming the new version was an improvement, the disagreement was chased down. The cause was one variable, `dtrain`, used for two purposes: watching validation loss while choosing rounds, and training the final model.

## Impact
- XGBoost's corrected accuracy is 97.29%, up 1.4 points from 95.93%, and it became the best single model.
- A conclusion already written down had to be retracted. With the bug, the 14-feature subset appeared to "nearly match" the full 36 features (a gap of about 0.5 points). Once both were fit correctly the gap was 1.5 points (95.76% against 97.29%).
- The cascaded classifier was unaffected: its helper function already refit on the full stage training set.

## Why it went unnoticed
The wrong number was believable. An earlier XGBoost bug had produced about 19% accuracy, which is random-guessing territory and announced itself at once. This one only reduced accuracy by about a point and nothing looked broken. It had also been copied into three scripts, so three runs agreed with each other.

## What changed
1. Distinct names for the two data sets: `dtrain_watch` for choosing rounds, `dtrain_final_full` for the scored model.
2. A row-count assertion before every final fit, now `assert_full_refit()` in `R/models.R`, with a test.
3. Shared logic lives once in a tested function (`train_xgb_tuned`), not in a block pasted into each script. The cascade stages were correct for exactly this reason.
4. When two independent implementations of the same calculation disagree, the disagreement is investigated before either number is trusted.

See [decision 0003](../decisions/0003-refit-on-the-full-training-set.md).
