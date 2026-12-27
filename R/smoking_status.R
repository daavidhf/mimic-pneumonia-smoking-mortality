# Classify a clinical note by the smoking history of the patient.
#
# Every mention of smoking in the note is checked. A mention is ignored when it is negated
# ("denies tobacco use") or refers to someone else ("father was a smoker"). One remaining
# mention is enough to count the patient as a current or former smoker.
library(stringr)

smoking_keyword <- "smokers?|smoking|smoked|smokes|tobacco|pack[- ]?years?|cigar(?:ette)?s?|nicotine"

# Text before the keyword, within the same sentence
negated_before <- paste(
  "\\bnon[- ]?$",
  "\\b(?:no(?! longer)|not|never|without)\\b[^,]{0,40}$",
  "\\b(?:denies|denied|denying|negative for|no history of)\\b.{0,60}$",
  "\\b(?:passive|second[- ]?hand)\\s*$",
  sep = "|"
)
relatives <- "father|mother|brother|sister|parents?|husband|wife|spouse|partner|son|daughter|family"
other_person <- paste0("\\b(?:", relatives, ")\\b(?:(?!\\band\\b)[^,]){0,30}$")

# Text after the keyword, such as "Tobacco: none"
negated_after <- paste0(
  "^\\s*(?:use|abuse|history|status|products)?\\s*[:\\-]?\\s*",
  "(?:none|never|denies|denied|negative|no(?! longer)\\b)"
)
# "has not smoked since 1990" describes a former smoker
former_after <- "^[^,]{0,20}\\b(?:since|for|in)\\b[^,]{0,20}\\d"

smoking_mentions <- function(note) {
  sentences <- str_split(str_squish(note), "[.;]")[[1]]
  found <- list()
  for (sentence in sentences) {
    position <- str_locate_all(sentence, regex(paste0("(?:", smoking_keyword, ")"), ignore_case = TRUE))[[1]]
    for (i in seq_len(nrow(position))) {
      before <- str_sub(sentence, 1, position[i, "start"] - 1)
      after <- str_sub(sentence, position[i, "end"] + 1)
      is_match <- function(text, pattern) str_detect(text, regex(pattern, ignore_case = TRUE))
      quit <- is_match(before, "\\bnot\\s*$") && is_match(after, former_after)
      excluded <- !quit && (is_match(before, negated_before) || is_match(before, other_person) ||
        is_match(after, negated_after))
      found[[length(found) + 1]] <- data.frame(text = str_trim(sentence), positive = !excluded)
    }
  }
  do.call(rbind, found)
}

# Returns the sentence that decides the class and 1 (smoker) or 0 (non-smoker or not mentioned).
classify_smoking <- function(notes) {
  rows <- lapply(notes, function(note) {
    mentions <- if (is.na(note)) NULL else smoking_mentions(note)
    if (is.null(mentions)) {
      return(data.frame(detected_text = "NOTHING DETECTED", is_smoker_notes = 0))
    }
    decisive <- if (any(mentions$positive)) which(mentions$positive)[1] else 1
    data.frame(detected_text = mentions$text[decisive], is_smoker_notes = as.numeric(any(mentions$positive)))
  })
  do.call(rbind, rows)
}
