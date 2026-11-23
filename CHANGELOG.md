# Changelog

All notable changes are listed here, newest first. The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [1.0.0] - 2026-11-23

### Added
- Tested helpers in `R/` (data loading and validation, the shared train/test split, accuracy, cluster purity, the cascade's tuned XGBoost stage) with a `testthat` suite
- Result tables in `results/` (model comparison, feature-selection summary, clustering purity) with tests that check them against the numbers in the README
- Decision records and a postmortem for the XGBoost refit bug in `docs/`
- Data documentation with the file's checksum, and `scripts/get_data.R` to verify it
- Continuous integration: parse every script and run the tests
- Licence (MIT), citation file, contributing guide

### Changed
- Scripts moved to `analysis/`, the report to `report/`; every script loads data and the split through the shared helpers instead of repeating that code
- The `hofa` factor-analysis code is fetched at a pinned commit instead of being copied in (it is GPL-2)

### Removed
- The dataset file, which has no data licence that allows redistribution
- Copied `hofa` source files

## [0.1.0] - 2026-08

Course submission: report, scripts, figures and data as handed in.
