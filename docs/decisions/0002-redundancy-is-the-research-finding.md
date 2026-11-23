# 0002. Six feature-selection methods, and redundancy as the finding

**Status:** accepted

## Context
A per-sensor ANOVA finds every sensor significant, which says nothing about whether the 36 features carry independent information. Methods that answer different questions can disagree.

## Decision
Run six methods that ask different things (ANOVA, PCA, multinomial LASSO, Boruta, recursive feature elimination, conditional permutation importance) and read them together instead of picking one winner. Treat "the features are redundant but none is noise" as the result of the first research question, and use it to explain the second.

## Consequences
- Boruta confirms all 36 features, LASSO keeps 30, RFE peaks at 14: consistent with redundancy, not with a short list of useful features.
- Conditional permutation importance is a diagnostic, not a selection rule: removing the features it scores as zero together fails, because they are redundant only given each other. It costs about 25 to 30 minutes, so it is off by default.
- Plain Random Forest importance is biased toward correlated features (Strobl et al., 2007), which is why the conditional version was included.
