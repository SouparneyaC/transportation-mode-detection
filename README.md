# Detecting Transportation Mode from Smartphone Sensors

Which of a phone's 36 sensor readings tell you whether someone is walking, standing still, or riding a bus, car or train, and which machine-learning method classifies the five modes best. A STAT 385 team project at the University of Illinois Chicago.

[![CI](https://github.com/SouparneyaC/transportation-mode-detection/actions/workflows/ci.yml/badge.svg)](https://github.com/SouparneyaC/transportation-mode-detection/actions/workflows/ci.yml)
![License: MIT](https://img.shields.io/badge/license-MIT-blue)
![R 4.5](https://img.shields.io/badge/R-4.5-blue)

Data: the US-TMD dataset from the University of Bologna (Carpineti et al., 2018). It is not included here; see [docs/data.md](docs/data.md).

## Overview

- 5,893 five-second windows of smartphone sensor data, 36 features from nine sensors, five roughly equal classes
- Six feature-selection methods, to ask how much of the 36 is real information and how much is repetition
- Nine models compared on one train/test split, from linear projections to tuned gradient boosting
- Two attempts to do better than tuned XGBoost: a two-stage classifier and a factor-analysis method from a 2026 paper
- The report ([report/Final_Project_Report.pdf](report/Final_Project_Report.pdf), 15 pages) and every script that produced its numbers

## Results

Test accuracy on 1,179 held-out windows. All models use the same split.

| Model | Test accuracy |
|---|---|
| **XGBoost, 36 features, tuned** | **97.29%** |
| Random forest + XGBoost ensemble | 97.20% |
| Two-stage (cascaded) XGBoost | 96.52% |
| Random forest, 14 selected features | 95.42% |
| Random forest, 36 features | 95.17% |
| Pruned classification tree | 89.14% |
| Random forest, 9 hand-picked features | 86.01% |
| Principal-component regression | 72.77% |
| PLS discriminant analysis | 65.31% |

![Test accuracy by model](plots/model_comparison_plot.png)

**Which features matter.** Boruta, which asks whether a feature beats a shuffled copy of itself, confirms all 36 features, so none is noise. Yet recursive feature elimination peaks at 14 features, and keeping only those costs 1.5 points (95.76% against 97.29% for XGBoost). Twelve of 36 principal components hold 90% of the variance, and the multinomial LASSO keeps 30. The features are repetitive, not useless.

![Accuracy as features are removed](plots/rfe_accuracy_plot.png)

**Why trees win.** The tree-based models beat the linear ones (PCR and PLS-DA) by 22 to 32 points. The modes do not separate along straight lines in sensor space, and the features are skewed: all 36 fail normality tests.

**Where the errors are.** Bus, Car and Train are mistaken for each other, almost never for Still or Walking. On those three classes alone, k-means clusters are about 44% pure whether they run on the raw features, on PCA, or on higher-order factor analysis, so the overlap is not a weak signal that a better projection would uncover.

![Bus, Car and Train under PCA and factor analysis](plots/vehicle_hfa_clustering.png)

**Trying to do better.** A two-stage classifier (Walking, Still or Vehicle first, then a Bus/Car/Train specialist) reached 96.52%, and higher-order factor analysis (Huang, Lu and Boudt, 2026) beat PCA at two components (51.48% against 41.82%) but its Gaussian-residual assumption fails on 100% of the features here. Neither passed single tuned XGBoost. The reasoning is in [docs/decisions/](docs/decisions/).

## A bug worth reading about

Three of my XGBoost scripts scored a model fit on only part of the training data and reported 95.93%. Refitting on all of it gives 97.29%, and one written conclusion about the 14-feature subset had to be retracted. What happened and what changed is in [docs/postmortems/xgboost-refit-bug.md](docs/postmortems/xgboost-refit-bug.md). The fix is now a tested function and an assertion in [R/models.R](R/models.R).

## Limits

- **No subject identifier.** The data does not say which of the 13 people recorded each window, so train and test rows can come from the same session. Windows within one session are correlated, which can make accuracy higher than it would be on a new person. A subject-wise split was not possible.
- **One split.** The results come from a single 80/20 split with seed 2026, so gaps of a few tenths of a point (XGBoost against the ensemble) cannot be told apart.
- **Balanced classes.** The dataset's authors rebalanced it by a procedure that is not documented. Accuracy here is how well five equal classes are told apart, not how common each mode is in real travel.
- **Phones differ.** Thirteen users with their own phones is a small sample of devices and habits.
- The factor-analysis result is descriptive; its theory does not hold on this data.

## Usage

R 4.5 or later. Put the dataset in `data/` (see [docs/data.md](docs/data.md)), then from the repository root:

```bash
Rscript scripts/get_data.R                     # checks the file and its checksum
Rscript analysis/final_project_analysis.R      # all nine models and six selection methods
Rscript analysis/vehicle_hfa_clustering.R      # clustering of Bus, Car and Train
Rscript tests/testthat.R                       # tests; no data or network needed
```

The report is rebuilt with `rmarkdown::render("report/Final_Project_Report.Rmd", knit_root_dir = getwd())`. The two factor-analysis scripts download the authors' code on first use ([decision 0005](docs/decisions/0005-fetch-hofa-do-not-vendor.md)). A rerun of the main script reproduces the report's model table exactly; the numbers above are checked against `results/` by the tests.

## Project Structure

```
├── R/                  # tested helpers: data loading, the split, metrics, tuned XGBoost, hofa fetch
├── analysis/           # the scripts that produced every result, section by section
├── report/             # the report source and its PDF
├── results/            # model comparison, feature-selection summary, clustering purity
├── plots/              # figures
├── docs/               # data, methodology, decision records, postmortem
├── scripts/            # data check
└── tests/              # testthat suite
```

## Notes

- This is coursework. It is not affiliated with the dataset's authors or with the authors of the `hofa` package.
- The conditional permutation importance check (about 25 to 30 minutes) is off by default; see [docs/methodology.md](docs/methodology.md).

## Credits

Completed as a two-person STAT 385 team project at the University of Illinois Chicago. This repository was rebuilt by Souparneya Chakrabarti, with Claude, an AI model from Anthropic, as a coding collaborator. To cite the work, use the "Cite this repository" box on GitHub, which reads `CITATION.cff`, and cite the dataset paper listed there.

## License

[MIT](LICENSE). The dataset and the `hofa` code are not included and keep their own terms.
