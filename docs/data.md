# Data

## Source

The Transportation Mode Detection (US-TMD) dataset, released by the University of Bologna:

> Carpineti, C., Lomonaco, V., Bedogni, L., Di Felice, M., & Bononi, L. (2018). Custom Dual Transportation Mode Detection by Smartphone Devices Exploiting Sensor Diversity. *Proc. of the 14th Workshop on Context and Activity Modeling and Recognition (IEEE COMOREA 2018).* [doi:10.1109/PERCOMW.2018.8480119](https://doi.org/10.1109/PERCOMW.2018.8480119)

- Project page: `cs.unibo.it/projects/us-tm2017`
- Code and the original download script: [github.com/vlomonaco/US-TransportationMode](https://github.com/vlomonaco/US-TransportationMode) (MIT-licensed code)
- Thirteen users recorded sensor data on their own phones over about 32 hours, in five modes: Still, Walking, Car, Bus, Train.

## The file used here

`dataset_5secondWindow[3].csv`, the third and richest of the three 5-second-window versions (D3). Each row is one 5-second window.

| | |
|---|---|
| Rows | 5,893 (Bus 1,178; Car 1,180; Still 1,179; Train 1,179; Walking 1,177) |
| Columns | `time`, 36 sensor features, `target` |
| Features | mean, minimum, maximum and standard deviation of nine sensors: accelerometer, gyroscope, gyroscope (uncalibrated), linear acceleration, orientation, rotation vector, game rotation vector, sound, speed |
| SHA-256 | `3ceeca54dd0f795eda7ada4a181f903248cbd65e81ebb434409458947f241382` |

The classes are balanced because the dataset's authors rebalanced it by a procedure that is not documented, so every accuracy here measures discrimination between five roughly equal classes, not how common each mode is in real travel.

## Why the file is not in this repository

The dataset page asks users to cite the paper but I could not find a licence for the data itself, only for the authors' code. Redistributing it without one would not be mine to do, so `data/` is git-ignored. Put the file in `data/` and run `Rscript scripts/get_data.R`, which checks the shape and the checksum above.

On 2026-11-23 the project page and the direct download links in the authors' script (`cs.unibo.it/projects/us-tm2017/static/dataset/...`) returned 404, so the script here does not download anything. The version used for the course came from a Kaggle copy.

## What the data cannot say

There is no subject identifier, so train and test rows can come from the same recording session. Windows from one session are correlated, which can make accuracy look better than it would on a new person. See the limits in the README.
