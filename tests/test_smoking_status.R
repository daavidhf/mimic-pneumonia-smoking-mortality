# Run from the repository root: Rscript tests/test_smoking_status.R
source("R/smoking_status.R")
source("tests/synthetic_notes.R")

result <- classify_smoking(synthetic_notes$text)$is_smoker_notes
failed <- synthetic_notes$text[result != synthetic_notes$expected]
if (length(failed) > 0) stop("Wrong class for:\n", paste("-", failed, collapse = "\n"))
cat("All", nrow(synthetic_notes), "invented notes classified as expected\n")
