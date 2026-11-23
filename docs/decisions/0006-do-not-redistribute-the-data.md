# 0006. Do not redistribute the dataset

**Status:** accepted

## Context
The first public version of this repository included the 2.9 MB data file. The dataset's authors ask users to cite their paper, and their code is MIT-licensed, but no licence for the data itself could be found.

## Decision
Keep `data/` out of the repository. Record the source, the exact file (name, row count, SHA-256) and how to check it (`scripts/get_data.R`, `docs/data.md`). Tests use small synthetic data with the same shape.

## Consequences
- Anyone reproducing the results must obtain the file themselves. The authors' download links returned 404 on 2026-11-23, so `docs/data.md` lists several sources.
- The checksum makes it possible to confirm they have the same file.
- CI never needs the real data.
