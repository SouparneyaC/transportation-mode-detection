# 0004. A cascaded classifier for the Bus/Car/Train confusion

**Status:** accepted as a documented alternative; not the recommended model

## Context
Every classifier confuses Bus, Car and Train with each other and rarely with Still or Walking. Walking sits far from the other classes in sensor space; the three vehicles sit close together.

## Decision
Split the five-class problem into two stages: stage one separates Still, Walking and a merged "Vehicle" class; stage two is a specialist trained only on true Bus, Car and Train rows. Each stage is tuned by grid search (24 settings of depth, learning rate and subsample) and refit on all of its training rows.

## Consequences
- Test accuracy 96.52%, below single tuned XGBoost (97.29%). Errors made by stage one cannot be undone by stage two, which costs more than the specialist gains.
- Soft routing, where stage one passes probabilities instead of a hard choice, is the obvious next step and was not tried.
- Reported because it was a serious attempt, with the result.
