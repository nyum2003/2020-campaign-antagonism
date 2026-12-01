# 02_llm_classification.R
# Rubric-based LLM classification of campaign speeches (Hyper- vs. Hypo-Antagonistic)
# using Google Gemini (gemini-2.0-flash) via `ellmer`, plus validation against human coding.
#
# Prerequisites:
#   Set GOOGLE_API_KEY in .Renviron (see .Renviron.example) or your environment before running.
#   By default, RUN_FULL_CORPUS is FALSE to prevent accidental API spend.

library(readr)
library(dplyr)
library(stringr)
library(caret)
library(ellmer)

RUN_FULL_CORPUS <- FALSE

api_key <- Sys.getenv("GOOGLE_API_KEY")
if (!nzchar(api_key)) {
  stop(
    "GOOGLE_API_KEY is not set. Copy .Renviron.example to .Renviron, ",
    "add your key, and restart R before running LLM inference.",
    call. = FALSE
  )
}

chat <- chat_google_gemini(model = "gemini-2.0-flash")

#' Build candidate-specific political science classification prompt
build_prompt <- function(text, candidate = c("Trump", "Biden")) {
  candidate <- match.arg(candidate)

  if (candidate == "Trump") {
    examples <- paste(
      '  - "Biden is corrupt,"',
      '  - "Crooked Joe Biden"',
      '  - "Sleepy Joe is evil"',
      sep = "\n"
    )
    thresholds <- paste(
      "THRESHOLDS for classifying speeches:",
      "- A speech is HYPER if and only if:",
      "  - It has more than 50 antagonistic statements, OR",
      "  - The overall volume of personal attacks would reasonably exceed 50 statements if counted.",
      "- A Trump speech is HYPO if it meets any of the following:",
      "  - Fewer than 7 clusters of insults (run-on groups of antagonistic phrases), OR",
      "  - Insults appear infrequently or briefly, OR",
      "  - Most of the speech covers policy, accomplishments, crowd interaction, campaign hype, or positive appeals,",
      "  - Fewer than 50 antagonistic statements.",
      "Important Note: Strong language alone does not make a speech hyper; consider frequency and overall dominance.",
      sep = "\n"
    )
    doubt_note <- "when in doubt lean hypo."
  } else {
    examples <- paste(
      '  - "Trump will ruin the country,"',
      '  - "We can\'t trust Trump!"',
      '  - "Trump is evil"',
      '  - "Can\'t be pro-American and pro-Trump"',
      '  - "True Danger!"',
      sep = "\n"
    )
    thresholds <- paste(
      "THRESHOLDS for classifying speeches:",
      "- A speech is HYPER if and only if:",
      "  - It has more than 8 antagonistic statements, OR",
      "  - The overall volume of personal attacks would reasonably exceed 8 statements if counted.",
      "- A Biden speech is HYPO if:",
      "  - Most of the speech covers policy, accomplishments, crowd interaction, campaign hype, or positive appeals, AND",
      "  - It has fewer than 8 antagonistic statements.",
      sep = "\n"
    )
    doubt_note <- "when in doubt lean hypo (there are more hypo speeches than you may think)."
  }

  paste0(
    "Pretend you are a political scientist. Read the following rules and thresholds, ",
    "then read the following campaign speech by ", candidate, ". ",
    "Classify it as HYPER-ANTAGONISTIC (hyper) or HYPO-ANTAGONISTIC (hypo).\n\n",
    "Rules:\n",
    "An Antagonistic Statement is:\n",
    "  - A phrase or sentence that utilizes emotionally charged, contentious, depreciative, or insulting language directed at political opposition or the opposing candidate.\n",
    "  - A statement used to mock or undermine an opponent's character, competence, honesty, or legitimacy.\n",
    "  - Language that promotes hostile discourse rather than civil policy-based disagreement.\n\n",
    "Antagonistic statements commonly contain terms such as:\n",
    "  corrupt, criminal, liar, lie, lying, fraud, cheat, shame, disgrace, betray, hypocrit*, ",
    "dishonest, evil, horrid, idiot, stupid, rigged, stolen, sham, hoax, witch hunt, coup, ",
    "fake news, regime, ego, egotistical, terrible, bad, crybaby, sad, radical, socialist, ",
    "marxist, extremist, mob, anarchist, fascist, racist, islamist, terror, terrorist, mental, ",
    "senile, sleepy, crazy, unhinged, incompetent, weak, puppet, worst, old, basement.\n\n",
    "Examples of antagonistic statements:\n", examples, "\n\n",
    thresholds, "\n\n",
    "Extra Analysis:\n",
    "  - Classify as hyper if attacks dominate the theme ('trashing a political opponent or opposing party') and make up a significant portion of the speech.\n\n",
    "OUTPUT RULE:\n",
    "Output EXACTLY one word:\n",
    "  hypo = Hypo-Antagonistic\n",
    "  hyper = Hyper-Antagonistic\n",
    "Just answer hyper or hypo and nothing else; ", doubt_note, "\n\n",
    "Speech text:\n", text
  )
}

#' Classify a single speech via Gemini with truncation and rate-limit sleep
classify_speech <- function(text, candidate = c("Trump", "Biden"), sleep_sec = 1, max_chars = 15000) {
  candidate <- match.arg(candidate)
  if (is.na(text) || !nzchar(trimws(text))) return(NA_character_)

  truncated <- str_sub(text, 1, max_chars)
  prompt <- build_prompt(truncated, candidate = candidate)

  out <- tryCatch({
    resp <- chat$chat(prompt)
    clean_resp <- trimws(tolower(resp))
    if (grepl("\\bhyper\\b", clean_resp)) {
      "Hyper"
    } else if (grepl("\\bhypo\\b", clean_resp)) {
      "Hypo"
    } else if (grepl("\\bneutral\\b", clean_resp)) {
      "Neutral"
    } else {
      "Error"
    }
  }, error = function(e) "Error")

  Sys.sleep(sleep_sec)
  out
}

label_to_binary <- function(x) {
  case_when(
    x == "Hyper" ~ 1L,
    x %in% c("Hypo", "Neutral") ~ 0L,
    TRUE ~ NA_integer_
  )
}

# --- 1. Validate against hand-coded sample ---
handcoded <- read_csv("data/handcoded/handcoding_sample.csv", show_col_types = FALSE) %>%
  mutate(CleanText = iconv(CleanText, from = "", to = "UTF-8", sub = " ")) %>%
  filter(!is.na(SpeechID), !is.na(CleanText)) %>%
  mutate(JN_antagonistic = ifelse(N_Handcoding == 1 | J_Handcoding == 1, 1L, 0L))

for (cand in c("Trump", "Biden")) {
  sub_df <- handcoded %>% filter(str_detect(POTUS, cand))
  sub_df <- sub_df %>%
    mutate(
      llm_label = vapply(CleanText, classify_speech, character(1), candidate = cand),
      llm_binary = label_to_binary(llm_label)
    ) %>%
    filter(!is.na(llm_binary))

  cat("\n=== Validation Confusion Matrix:", cand, "===\n")
  cm <- confusionMatrix(
    factor(sub_df$llm_binary, levels = c(0, 1)),
    factor(sub_df$JN_antagonistic, levels = c(0, 1)),
    mode = "prec_recall",
    positive = "1"
  )
  print(cm)
}

# --- 2. Optional: Run full corpus inference ---
if (RUN_FULL_CORPUS) {
  trump_corpus <- read_csv("data/raw/trump_speeches.csv", show_col_types = FALSE) %>%
    mutate(CleanText = iconv(CleanText, from = "", to = "UTF-8", sub = " ")) %>%
    filter(!is.na(SpeechID), !is.na(CleanText)) %>%
    mutate(
      llm_what = vapply(CleanText, classify_speech, character(1), candidate = "Trump"),
      llm_hyper_or_hypo1 = label_to_binary(llm_what)
    )
  write_csv(trump_corpus, "data/predictions/trump_llm_predictions.csv")

  biden_corpus <- read_csv("data/raw/biden_speeches.csv", show_col_types = FALSE) %>%
    mutate(CleanText = iconv(CleanText, from = "", to = "UTF-8", sub = " ")) %>%
    filter(!is.na(SpeechID), !is.na(CleanText)) %>%
    mutate(
      llm_what1 = vapply(CleanText, classify_speech, character(1), candidate = "Biden"),
      llm_hyper_or_hypo1 = label_to_binary(llm_what1)
    )
  write_csv(biden_corpus, "data/predictions/biden_llm_predictions.csv")
}
