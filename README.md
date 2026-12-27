# Smoking Status and Mortality in Pneumonia Admissions (MIMIC-III)

Is smoking associated with mortality among patients admitted to hospital with pneumonia? An
observational study that combines diagnostic codes with free-text discharge summaries.

Three-person team project for the **Electronic Health Records** course, MSc in Health Data Science (URV).

## Key results

> These are the results of the original course project, obtained with
> [this version of the code](https://github.com/daavidhf/mimic-pneumonia-smoking-mortality/blob/dfc2a0e499acdfb95771a24a8f8a896549022cbb/notebooks/smoking_mortality_analysis.ipynb).
> The smoking-status rules and the handling of deaths on the day of admission were corrected afterwards.
> The corrected code has been tested on invented data but not re-run on MIMIC-III, so these figures may change.

- **Cohort:** 1,098 admissions with pneumonia as primary diagnosis (ICD-9 480–486).
- **Exposure:** 563 admissions classified as smokers. Regex on discharge summaries added 409 of
  them, which diagnostic codes alone would have missed.
- **Outcome:** no significant association with death in hospital or within 30 days of discharge after adjusting for
  age and sex (OR 0.75, 95% CI 0.56–1.01).

## Methods

1. **Cohort selection** (SQL): admissions with a primary ICD-9 code for pneumonia (480–486).
2. **Smoking status**: diagnostic codes combined with regex on discharge summaries,
   ignoring negated mentions and relatives (`R/smoking_status.R`).
3. **Analysis** (R): logistic regression adjusted for age and sex.

## Limitations

- **Residual confounding:** the model adjusts only for age and sex.
- **Misclassification:** smoking status depends on what was coded or written in the notes. The regex
  rules pass the tests on invented sentences, but have not been validated against manual annotation.
- **Former smokers** (ICD-9 V15.82) are grouped with current smokers.
- **Repeated admissions** of the same patient are treated as independent, and there is no explicit age filter.

A natural next step is LLM-based extraction from the notes, validated against manual annotation.
Under the data licence, that calls for a model run locally.

## Data access

**This repository contains no patient data**: no extracts, no note text and no patient or
admission identifiers. Only code and aggregate results are shared.

MIMIC-III is distributed by PhysioNet under a credentialed licence. To run the code:

1. Become a credentialed user on [PhysioNet](https://physionet.org/).
2. Complete the CITI "Data or Specimens Only Research" training and submit it.
3. Sign the data use agreement for [MIMIC-III v1.4](https://physionet.org/content/mimiciii/1.4/).
4. Load the database on your own machine and keep all extracts and credentials out of Git.

The [open 100-patient demo](https://www.physionet.org/content/mimiciii-demo/1.4/) lets you try the
structured queries, but it has no clinical notes. For the text-mining step, use the invented
sentences in `tests/synthetic_notes.R`.

## Database connection

The R code reads the MySQL connection settings from environment variables (port 3306). Copy
`.Renviron.example` to `.Renviron` and fill in the values. The notebook loads it from the repository root:

| Variable | Value |
|---|---|
| `MIMIC_USER` | Database user |
| `MIMIC_PASSWORD` | Database password |
| `MIMIC_HOST` | Server address |
| `MIMIC_DB` | Name of the MIMIC-III database |

`.Renviron` is listed in `.gitignore`, so credentials stay on your machine.

## Running the code

```bash
# install.packages(c("dplyr", "tidyr", "tibble", "stringr", "ggplot2", "scales", "RMariaDB"))
jupyter notebook notebooks/smoking_mortality_analysis.ipynb   # needs the R kernel (IRkernel)
```

The notebook is published without outputs, because they can contain patient data. Clear them again before every commit:

```bash
jupyter nbconvert --clear-output --inplace notebooks/smoking_mortality_analysis.ipynb
```

The rules can be tested without MIMIC-III access:

```bash
Rscript tests/test_smoking_status.R
```

The three figures are saved in `notebooks/figures/`.

## References

- Johnson, A., Pollard, T., & Mark, R. (2016). *MIMIC-III Clinical Database* (version 1.4). PhysioNet. https://doi.org/10.13026/C2XW26
- Johnson, A. E. W., et al. (2016). MIMIC-III, a freely accessible critical care database. *Scientific Data*, 3, 160035.
