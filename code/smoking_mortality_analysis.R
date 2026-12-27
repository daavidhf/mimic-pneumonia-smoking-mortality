# Smoking status and mortality in pneumonia admissions (MIMIC-III)
# Requires credentialed access to MIMIC-III v1.4. Never commit query results or note text.

# ---- Setup ----
library(dplyr)
library(tidyr)
library(tibble)
library(lubridate)
library(stringr)
library(ggplot2)
library(RMariaDB)
library(scales)  # percentages

dir.create("figures", showWarnings = FALSE)

# ---- Database connection ----
con <- dbConnect(
  drv = RMariaDB::MariaDB(),
  username = Sys.getenv("MIMIC_USER"),
  password = Sys.getenv("MIMIC_PASSWORD"),
  host = Sys.getenv("MIMIC_HOST"),
  dbname = Sys.getenv("MIMIC_DB"),
  port = 3306
)

# ---- Pneumonia types ----
df1 <- "
SELECT
    di.ICD9_CODE,
    did.LONG_TITLE,
    COUNT(DISTINCT di.HADM_ID) AS N
FROM DIAGNOSES_ICD di
JOIN D_ICD_DIAGNOSES did ON di.ICD9_CODE = did.ICD9_CODE
WHERE SUBSTRING(di.ICD9_CODE, 1, 3) BETWEEN '480' AND '486'
AND di.SEQ_NUM = 1
GROUP BY di.ICD9_CODE, did.LONG_TITLE;
"

df_pneum_type <- dbGetQuery(con, df1)

# 1. Prepare data
df_plot <- df_pneum_type %>%
  arrange(N) %>%
  mutate(
    LONG_TITLE = str_trunc(LONG_TITLE, 50),
    N = as.numeric(N)
  )

# 2. Lollipop chart
ggplot(df_plot, aes(x = reorder(LONG_TITLE, N), y = N)) +
  # Connection lines
  geom_segment(aes(xend = reorder(LONG_TITLE, N), yend = 0),
               color = "gray90", size = 0.5) +
  # Points coloured by count
  geom_point(aes(color = N), size = 2) +
  # Numbers at the end
  geom_text(aes(label = N), hjust = -0.3, size = 2.8, fontface = "bold") +
  # Color palette
  scale_color_gradient(low = "#74a9cf", high = "#045a8d") +
  coord_flip() +
  theme_minimal() +
  labs(
        title = "Distribution by Type of Pneumonia",
        subtitle = "Based on database records",
    x = NULL,
    y = "Number of cases (N)"
  ) +
  theme(
    legend.position = "none",
    # Reduce the font size of titles.
    axis.text.y = element_text(size = 7),
    panel.grid.major.y = element_blank(),
    plot.margin = margin(10, 40, 10, 10)
  ) +
  # Extra space on the right for text labels
  scale_y_continuous(expand = expansion(mult = c(0, 0.15)))

# ---- Pneumonia cohort (primary diagnosis, ICD-9 480-486) ----
sql <- "
SELECT
    di.SUBJECT_ID,
    p.GENDER,
    p.DOB,
    p.DOD,
    di.HADM_ID,
    a.ADMITTIME,
    a.DISCHTIME,
    di.ICD9_CODE,
    did.LONG_TITLE,
    di.SEQ_NUM
FROM DIAGNOSES_ICD di
JOIN D_ICD_DIAGNOSES did ON di.ICD9_CODE = did.ICD9_CODE
JOIN PATIENTS p ON di.SUBJECT_ID = p.SUBJECT_ID
JOIN ADMISSIONS a ON di.HADM_ID = a.HADM_ID
WHERE SUBSTR(di.ICD9_CODE, 1, 3) BETWEEN '480' AND '486'
AND di.SEQ_NUM = 1
ORDER BY di.SUBJECT_ID ASC;
"

df_pneum <- dbGetQuery(con, sql)

# ---- Discharge summaries ----
target_hadm_ids <- unique(df_pneum$HADM_ID)
ids_list_sql <- paste(target_hadm_ids, collapse = ", ")

sql <- paste0("
SELECT SUBJECT_ID,
    HADM_ID,
    CHARTDATE,
    CATEGORY,
    DESCRIPTION,
    TEXT
FROM NOTEEVENTS
WHERE HADM_ID IN (", ids_list_sql, ")
AND CATEGORY = 'Discharge summary'
AND (ISERROR IS NULL OR ISERROR != 1)
ORDER BY SUBJECT_ID, CHARTDATE
")

df_notes <- dbGetQuery(con, sql)

# ---- Smoking status from notes ----
keywords_positive <- "smoker|tobacco|pack-year|smoking|cigar|nicotine|cigarettes"
keywords_negative <- "non-smoker|non\\s+smoker|never\\s+smoked|no.+smoking|no.+tobacco|denies|negative|father|mother|brother|sister|family"

df_notes_refined <- df_notes %>%
  mutate(
    detected_text = str_extract(TEXT, regex(paste0("[^,.;\\n]*(", keywords_positive, ")[^,.;\\n]"), ignore_case = TRUE)),
    detected_text = trimws(detected_text), # delete white spaces
    detected_text = replace_na(detected_text, "NOTHING DETECTED"),

    is_smoker_notes = case_when(
      detected_text == "NOTHING DETECTED" ~ 0,
      # If a positive keyword was found, BUT there is a negative keyword nearby (in the same fragment) -> 0
      str_detect(detected_text, regex(keywords_negative, ignore_case = TRUE)) ~ 0,
      # If found positive and there is NO negative -> 1
      TRUE ~ 1
    )
  )

# ---- Smoking status from diagnostic codes ----
smoking_codes_sql <- "
SELECT *
FROM D_ICD_DIAGNOSES did
WHERE LOWER(did.LONG_TITLE) LIKE '%cig%'
OR LOWER(did.LONG_TITLE) LIKE '%tobacco%'
OR LOWER(did.LONG_TITLE) LIKE '%smoker%'
OR LOWER(did.LONG_TITLE) LIKE '%pack-day%'
"

smoking_codes <- dbGetQuery(con, smoking_codes_sql)
smoking_codes

sql <- paste0("
SELECT DISTINCT HADM_ID, SUBJECT_ID,
    MAX(CASE WHEN (ICD9_CODE = '3051' OR ICD9_CODE = 'V1582' OR ICD9_CODE = '98984' OR ICD9_CODE = 'E8694')
        THEN 1
        ELSE 0
        END) AS is_smoker_code
FROM DIAGNOSES_ICD
WHERE HADM_ID IN (", ids_list_sql, ")
GROUP BY HADM_ID, SUBJECT_ID;
")

df_smokers_code <- dbGetQuery(con, sql)

# ---- Agreement between notes and codes ----
df_smokers <- df_notes_refined %>%
select(SUBJECT_ID, HADM_ID, detected_text, is_smoker_notes) %>%
full_join(df_smokers_code, by = c("SUBJECT_ID", "HADM_ID")) %>%
mutate(
    detected_text = replace_na(detected_text, "NOTES NOT EXIST"),
    is_smoker_notes = replace_na(is_smoker_notes, 0)
  )

df_smokers %>%
filter(is_smoker_notes == 1) %>%
filter(is_smoker_code == 0) %>%
mutate(case_type = case_when(
detected_text == "NOTES NOT EXIST" ~ "NOTES NOT EXIST",
detected_text == "NOTHING DETECTED" ~ "NOTHING DETECTED",
TRUE ~ "REAL DISCREPANCIES"
)) %>%
count(case_type)

df_smokers %>%
filter(is_smoker_notes == 0) %>%
filter(is_smoker_code == 1) %>%
mutate(case_type = case_when(
detected_text == "NOTES NOT EXIST" ~ "NOTES NOT EXIST",
detected_text == "NOTHING DETECTED" ~ "NOTHING DETECTED",
TRUE ~ "REAL DISCREPANCIES"
)) %>%
count(case_type)

# ---- Final cohort ----
df_smokers_final <- df_smokers %>%
  group_by(SUBJECT_ID, HADM_ID) %>%
  summarise(
    detected_text = if (all(is.na(detected_text))) {
      NA_character_
    } else {
      # If there is text, clean up the NAs, remove duplicates, and merge.
      paste(unique(na.omit(detected_text)), collapse = " | ")
    },
    # max() returns 1 if there is at least one 1. If all are 0, it returns 0.
    is_smoker_notes = max(is_smoker_notes),
    is_smoker_code = max(is_smoker_code),


  ) %>%
  ungroup()

final_cohort <- df_pneum %>%
  left_join(df_smokers_final, by = c("SUBJECT_ID", "HADM_ID"))

nrow(final_cohort)

conf_matrix <- table(CODE = final_cohort$is_smoker_code,
                     NOTES = final_cohort$is_smoker_notes)

print("Confusion Matrix")
print(conf_matrix)

# Create a smoking status variable
df_final <- final_cohort %>%
  mutate(
    smoker_status = ifelse(is_smoker_notes == 1 | is_smoker_code == 1, "Smoker", "Non-smoker"),
    smoker_status = as.factor(smoker_status)
  )

# ---- Smoking status distribution ----
# Summary: number of admissions by category
smoker_summary <- df_final %>%
  group_by(smoker_status) %>%
  summarise(count = n()) %>%
  ungroup()

# Bar chart
distribution_graph <- ggplot(smoker_summary, aes(x = smoker_status, y = count, fill = smoker_status)) +
  geom_col(width = 0.5, show.legend = FALSE) +
  geom_text(aes(label = count), vjust = -0.5, size = 5) +
  scale_fill_manual(values = c("Non-smoker" = "#404040", "Smoker" = "#969696")) +
  labs(
    title = "Smoking status among admissions with pneumonia",
    x = "Smoking status",
    y = "Number of admissions"
  ) +
  theme_minimal(base_size = 14) +
  theme(
    plot.title = element_text(face = "bold", hjust = 0.5),
    axis.title = element_text(face = "bold"),
    axis.text = element_text(face = "bold")
  ) +
  ylim(0, max(smoker_summary$count) * 1.1)  # labels spacing

ggsave("figures/Distribution.png", distribution_graph, width = 10, height = 6, dpi = 300)
distribution_graph

# ---- Mortality (in hospital or within 30 days of discharge) ----
# We ensure that dates are in POSIXct format.
df_mortality <- df_final %>%
  mutate(
    ADMITTIME = as.POSIXct(ADMITTIME),
    DISCHTIME = as.POSIXct(DISCHTIME),
    DOD = as.POSIXct(DOD)
  )

# Create mortality column
# 1 = died during hospitalization or within 30 days after discharge
# 0 = did not die or missing information
df_mortality <- df_mortality %>%
  mutate(mortality = ifelse(
    !is.na(DOD) & (DOD >= ADMITTIME) & (DOD <= (DISCHTIME + days(30))),
    1,
    0
  ))

# Verify results
cat("Total deaths associated with the admission:", sum(df_mortality$mortality), "\n")

# Mortality
mortality_summary <- df_mortality %>%
  group_by(smoker_status) %>%
  summarise(
    deaths = sum(mortality),
    total = n(),
    mortality_rate = deaths / total
  ) %>%
  ungroup()

# Bar chart
mortality_graph <- ggplot(mortality_summary, aes(x = smoker_status, y = mortality_rate, fill = smoker_status)) +
  geom_col(width = 0.5, show.legend = FALSE) +
  geom_text(aes(label = paste0(deaths, " / ", total)), vjust = -0.5, size = 5) +
  scale_y_continuous(labels = percent_format(accuracy = 1), limits = c(0, max(mortality_summary$mortality_rate)*1.2)) +
  scale_fill_manual(values = c("Non-smoker" = "#404040", "Smoker" = "#969696")) +
  labs(
    title = "In-hospital or 30-day post-discharge mortality by smoking status",
    x = "Smoking status",
    y = "Mortality (%)"
  ) +
  theme_minimal(base_size = 14) +
  theme(
    plot.title = element_text(face = "bold", hjust = 0.5),
    axis.title = element_text(face = "bold"),
    axis.text = element_text(face = "bold")
  )

ggsave("figures/Mortality.png", mortality_graph, width = 10, height = 6, dpi = 300)
mortality_graph

# ---- Unadjusted model ----
df_mortality$smoker_status <- relevel(df_mortality$smoker_status, ref = "Non-smoker")

fit_unadj <- glm(
  mortality ~ smoker_status,
  data = df_mortality,
  family = binomial
)

fit_unadj

glm_results <- exp(cbind(OR = coef(fit_unadj), confint(fit_unadj)))
glm_results

# ---- Model adjusted for age and sex ----
df_mortality_adj <- df_mortality %>%
  mutate(
    age = as.numeric(difftime(ADMITTIME, DOB, units = "days")) / 365.25
  )

df_mortality_adj <- df_mortality_adj %>%
  mutate(
    age = ifelse(age > 89, 89, age)
  )

df_mortality_adj$smoker_status <- relevel(df_mortality_adj$smoker_status, ref = "Non-smoker")

fit <- glm(
  mortality ~ smoker_status + age + GENDER,
  data = df_mortality_adj,
  family = binomial
)

fit

adj_glm_results <- exp(cbind(OR = coef(fit), confint(fit)))
adj_glm_results

# ---- Odds ratio plot ----
# Odds ratios from both models
forest_data <- tibble(
  Model = c("Unadjusted", "Adjusted"),
  OR = c(glm_results["smoker_statusSmoker", "OR"], adj_glm_results["smoker_statusSmoker", "OR"]),
  Lower = c(glm_results["smoker_statusSmoker", "2.5 %"], adj_glm_results["smoker_statusSmoker", "2.5 %"]),
  Upper = c(glm_results["smoker_statusSmoker", "97.5 %"], adj_glm_results["smoker_statusSmoker", "97.5 %"])
)
forest_data

OR_graph <- ggplot(forest_data, aes(x = Model, y = OR, ymin = Lower, ymax = Upper)) +
  geom_pointrange(color = "#404040", size = 1) +
  geom_hline(yintercept = 1, linetype = "dashed", color = "#969696") +
  coord_flip() +
  ylim(0, max(forest_data$Upper) * 1.1) +
  ylab("Odds Ratio (95% CI)") +
  xlab("") +
  theme_minimal(base_size = 14)

ggsave("figures/OR.png", OR_graph, width = 10, height = 6, dpi = 300)
OR_graph
