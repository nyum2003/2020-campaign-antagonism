# 03_dictionary_regression.R
# Supplemental dictionary-based text analysis (quanteda) measuring antagonistic keyword
# frequency and density (%) across the Trump and Biden corpora, with OLS trend regressions.

library(readr)
library(dplyr)
library(lubridate)
library(quanteda)
library(broom)

antagonistic_dict <- dictionary(list(
  antagonistic = c(
    "corrupt", "criminal", "liar", "lie", "lying", "fraud", "cheat",
    "shame", "disgrace", "betray", "hypocrit*", "dishonest", "evil", "horrid", "idiot", "stupid",
    "rigged", "stolen", "sham", "hoax", "witch hunt", "coup",
    "fake news", "regime", "ego", "egotistical", "terrible", "bad", "crybaby", "sad",
    "radical", "socialist", "marxist", "extremist", "mob",
    "anarchist", "fascist", "racist", "islamist", "terror", "terrorist", "mental",
    "senile", "sleepy", "crazy", "unhinged", "incompetent",
    "weak", "puppet", "worst", "old", "basement"
  )
))

#' Compute dictionary antagonism counts, percentages, and binary above-mean flags
score_corpus <- function(csv_path, candidate_label) {
  df <- read_csv(csv_path, show_col_types = FALSE) %>%
    mutate(
      CleanText = iconv(CleanText, from = "", to = "UTF-8", sub = " ")
    ) %>%
    filter(!is.na(SpeechID), !is.na(CleanText), nzchar(trimws(CleanText))) %>%
    mutate(
      Date = mdy(Date),
      Candidate = candidate_label
    ) %>%
    filter(!is.na(Date))

  corp <- corpus(df, text_field = "CleanText")
  toks_clean <- tokens(corp, remove_punct = TRUE, remove_numbers = TRUE, remove_symbols = TRUE)
  dict_counts <- tokens(corp) %>%
    dfm() %>%
    dfm_lookup(dictionary = antagonistic_dict) %>%
    convert(to = "data.frame")

  df %>%
    mutate(
      total_words = ntoken(toks_clean),
      antagonism_count = dict_counts$antagonistic,
      antagonism_pct = (antagonism_count / total_words) * 100,
      is_hyper_dict = ifelse(antagonism_pct > mean(antagonism_pct, na.rm = TRUE), 1L, 0L)
    )
}

trump_scored <- score_corpus("data/raw/trump_speeches.csv", "Trump")
biden_scored <- score_corpus("data/raw/biden_speeches.csv", "Biden")

combined_scored <- bind_rows(
  trump_scored %>% select(SpeechID, Candidate, Date, total_words, antagonism_count, antagonism_pct, is_hyper_dict),
  biden_scored %>% select(SpeechID, Candidate, Date, total_words, antagonism_count, antagonism_pct, is_hyper_dict)
)

dir.create("outputs/tables", recursive = TRUE, showWarnings = FALSE)
write_csv(combined_scored, "outputs/tables/dictionary_antagonism_scores.csv")

# OLS regressions over time
run_regressions <- function(df, candidate_label) {
  m_count <- lm(antagonism_count ~ Date, data = df)
  m_pct <- lm(antagonism_pct ~ Date, data = df)

  cat("\n===", candidate_label, "Dictionary OLS Summary (N =", nrow(df), ") ===\n")
  cat("Mean antagonistic terms per speech:", round(mean(df$antagonism_count, na.rm = TRUE), 2), "\n")
  cat("Mean antagonistic density (%):     ", round(mean(df$antagonism_pct, na.rm = TRUE), 3), "\n\n")
  print(summary(m_pct))

  bind_rows(
    tidy(m_count) %>% mutate(Candidate = candidate_label, Outcome = "antagonism_count"),
    tidy(m_pct) %>% mutate(Candidate = candidate_label, Outcome = "antagonism_pct")
  )
}

reg_results <- bind_rows(
  run_regressions(trump_scored, "Trump"),
  run_regressions(biden_scored, "Biden")
)

write_csv(reg_results, "outputs/tables/dictionary_regression_results.csv")
cat("\nSaved tables to outputs/tables/\n")
