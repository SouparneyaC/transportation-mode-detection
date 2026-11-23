# Contributing

Bug reports, documentation fixes and small pull requests are welcome.

## Setup

R 4.5 or later, then from the repository root:

```r
install.packages(c("glmnet", "nnet", "pls", "rpart", "rpart.plot", "randomForest",
                   "xgboost", "Boruta", "nortest", "sgt", "PerformanceAnalytics", "Iso", "testthat"))
```

Run the tests with `Rscript tests/testthat.R`. They need no data and no network.

## What fits

- Fixes to scripts and docs, with the command you ran to check the change.
- Shared logic goes in `R/` with a test, not pasted into a script (see the [refit postmortem](docs/postmortems/xgboost-refit-bug.md) for why).
- A change that moves a published number needs the updated `results/` table and README in the same pull request.

## What does not

- The dataset or any copy of it. Link to it.
- Third-party source files. `hofa` is fetched at a pinned commit on purpose (see [decision 0005](docs/decisions/0005-fetch-hofa-do-not-vendor.md)).
