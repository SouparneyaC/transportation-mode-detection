# Methodology

Two connected questions on one dataset:

1. **Which sensor features matter, and how redundant are the 36?**
2. **Which machine-learning method classifies transportation mode best, and why?**

The answer to the first explains the second: the 36 features overlap heavily and are not normally distributed, and that structure suits tree-based methods.

## Evaluation

One 80/20 split, seed 2026, in `R/data.R` (`split_train_test`). Every model is trained on the 4,714 training rows and scored on the same 1,179 test rows. Hyperparameters are chosen on a validation split carved from the training rows only, and the scored model is then refit on every training row (`assert_full_refit`).

## Question 1: six ways to ask what matters

| Method | What it answers | Script section |
|---|---|---|
| ANOVA per sensor | Does each sensor's mean differ across modes at all? | 3 |
| PCA | How many directions carry the variance? (12 of 36 components hold 90%) | 6 |
| Multinomial LASSO | Which features survive an L1 penalty? (30 of 36 at the best penalty) | 7 |
| Boruta | Does each feature beat a shuffled copy of itself? (36 of 36 do) | 8 |
| Recursive feature elimination | How few features keep the accuracy? (peak at 14) | 9 |
| Conditional permutation importance (Strobl et al., 2007) | Does a feature add information beyond its correlated partners? Optional, about 25 to 30 minutes | 10 |

Boruta says no feature is noise; RFE says 14 are enough; conditional importance says most are redundant given the rest. Together: the features are redundant, not useless.

## Question 2: nine models

Penalised and projection methods (PCR, PLS-DA), a pruned tree, random forests on 9, 14 and 36 features, tuned XGBoost, a cascaded classifier, and a random-forest plus XGBoost ensemble. Tree-based models beat the linear ones by 25 to 30 points. See `results/model_comparison.csv`.

## Where the errors are

Bus, Car and Train are confused with each other, not with Still or Walking. Unsupervised k-means on those three classes gives purity of about 0.44 whether it runs on the raw features, on PCA, or on higher-order factor analysis (`results/clustering_purity.csv`), so the overlap is not a weak linear signal that a better projection would reveal.

## Reproducing

```bash
Rscript scripts/get_data.R
Rscript analysis/final_project_analysis.R      # sections 1 to 21, about 5 minutes
Rscript analysis/distribution_check.R          # report section 2.3
Rscript analysis/hfa_analysis.R                # report section 4.4
Rscript analysis/vehicle_hfa_clustering.R      # report section 5.1
```

Section 10 is off by default; set `RUN_SLOW_CONDITIONAL_IMPORTANCE_CHECK <- TRUE` at the top of `analysis/final_project_analysis.R` to run it.
