# Invented sentences for testing the smoking-status regex.
# Written from scratch: none of them comes from MIMIC-III or from any real patient.
synthetic_notes <- data.frame(
  text = c(
    "Social history: current smoker, one pack per day.",
    "Former smoker, quit ten years ago.",
    "Tobacco: 20 pack-years.",
    "Patient denies tobacco use.",
    "Never smoker. Drinks socially.",
    "Non-smoker, lives with spouse.",
    "Father was a heavy smoker; patient has never smoked.",
    "Smoke alarm installed at home.",
    "Lives alone, retired teacher."
  ),
  expected = c(
    "smoker", "smoker", "smoker",
    "non-smoker", "non-smoker", "non-smoker", "non-smoker",
    "not mentioned", "not mentioned"
  )
)
