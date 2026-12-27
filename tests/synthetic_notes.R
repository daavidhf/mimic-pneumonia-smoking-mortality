# Invented sentences for testing the smoking-status rules.
# Written from scratch: none of them comes from MIMIC-III or from any real patient.
smoker <- c(
  "Social history: current smoker, one pack per day.",
  "Former smoker, quit ten years ago.",
  "He is a smoker.",
  "Tobacco: 20 pack-years.",
  "Smokes cigarettes daily.",
  "No alcohol, 30 pack-year history.",
  "Has not smoked since 1990.",
  "No longer smoking.",
  "Denies current tobacco use. Former smoker.",
  "Father was a smoker. Patient smoked for ten years.",
  "Lives with wife and smokes daily.",
  "Known to be a\nsmoker"
)
non_smoker <- c(
  "Patient denies tobacco use.",
  "Denies alcohol, tobacco, or drug use.",
  "Never smoker. Drinks socially.",
  "Never smoker drinks socially.",
  "Non-smoker, lives with spouse.",
  "Nonsmoker.",
  "Tobacco: none.",
  "Smoking: never",
  "No tobacco or alcohol.",
  "Father was a heavy smoker; patient has never smoked.",
  "Exposed to second-hand smoking at work."
)
not_mentioned <- c("Smoke alarm installed at home.", "Lives alone, retired teacher.")

synthetic_notes <- data.frame(
  text = c(smoker, non_smoker, not_mentioned),
  expected = rep(c(1, 0, 0), c(length(smoker), length(non_smoker), length(not_mentioned)))
)
