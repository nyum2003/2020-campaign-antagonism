# 05_export_dashboard_data.R
# Exports a compact JSON bundle (docs/data/dashboard_data.json) for the
# interactive GitHub Pages dashboard, combining raw speech metadata,
# quanteda dictionary counts/top terms, Gemini predictions, and human labels.

library(readr)
library(dplyr)
library(stringr)
library(lubridate)
library(quanteda)
library(jsonlite)

antagonistic_terms <- c(
  "corrupt", "criminal", "liar", "lie", "lying", "fraud", "cheat",
  "shame", "disgrace", "betray", "hypocrit*", "dishonest", "evil", "horrid", "idiot", "stupid",
  "rigged", "stolen", "sham", "hoax", "witch hunt", "coup",
  "fake news", "regime", "ego", "egotistical", "terrible", "bad", "crybaby", "sad",
  "radical", "socialist", "marxist", "extremist", "mob",
  "anarchist", "fascist", "racist", "islamist", "terror", "terrorist", "mental",
  "senile", "sleepy", "crazy", "unhinged", "incompetent",
  "weak", "puppet", "worst", "old", "basement"
)

antagonistic_dict <- dictionary(list(antagonistic = antagonistic_terms))

clean_utf8 <- function(x) {
  iconv(x, from = "", to = "UTF-8", sub = " ")
}

handcoded <- read_csv("data/handcoded/handcoding_sample.csv", show_col_types = FALSE) %>%
  filter(!is.na(SpeechID)) %>%
  mutate(
    human_label = ifelse(N_Handcoding == 1 | J_Handcoding == 1, "Hyper", "Hypo")
  ) %>%
  distinct(SpeechID, .keep_all = TRUE) %>%
  select(SpeechID, human_label)

process_candidate <- function(raw_path, pred_path, candidate_name, pred_label_col) {
  raw_df <- read_csv(raw_path, show_col_types = FALSE) %>%
    mutate(
      CleanText = clean_utf8(CleanText),
      SpeechTitle = clean_utf8(SpeechTitle),
      Summary = clean_utf8(Summary)
    ) %>%
    filter(!is.na(SpeechID), !is.na(CleanText), nzchar(trimws(CleanText))) %>%
    mutate(Date = mdy(Date)) %>%
    filter(!is.na(Date)) %>%
    distinct(SpeechID, .keep_all = TRUE)

  pred_df <- read_csv(pred_path, show_col_types = FALSE) %>%
    filter(!is.na(SpeechID), !is.na(llm_hyper_or_hypo1)) %>%
    distinct(SpeechID, .keep_all = TRUE) %>%
    transmute(
      SpeechID,
      llm_label = .data[[pred_label_col]],
      llm_binary = as.integer(llm_hyper_or_hypo1)
    )

  corp <- corpus(raw_df, text_field = "CleanText")
  toks_clean <- tokens(corp, remove_punct = TRUE, remove_numbers = TRUE, remove_symbols = TRUE)
  toks_all <- tokens(corp)

  dict_dfm <- dfm(toks_all) %>% dfm_lookup(dictionary = antagonistic_dict)
  dict_counts <- convert(dict_dfm, to = "data.frame")

  # Per-term frequencies (including multi-word phrases like "fake news" and "witch hunt")
  toks_phrased <- tokens_compound(toks_all, pattern = phrase(c("fake news", "witch hunt")))
  term_dfm <- dfm(toks_phrased) %>%
    dfm_select(pattern = gsub(" ", "_", antagonistic_terms), valuetype = "glob")
  term_mat <- as.matrix(term_dfm)
  term_names <- colnames(term_mat)

  top_terms_per_doc <- lapply(seq_len(nrow(term_mat)), function(i) {
    row_vals <- term_mat[i, ]
    nz <- sort(row_vals[row_vals > 0], decreasing = TRUE)
    if (length(nz) == 0) return(list())
    top_k <- head(nz, 8)
    lapply(names(top_k), function(nm) {
      list(term = gsub("_", " ", nm), count = as.integer(top_k[[nm]]))
    })
  })

  corpus_term_totals <- sort(colSums(term_mat), decreasing = TRUE)
  top_corpus_terms <- lapply(names(head(corpus_term_totals[corpus_term_totals > 0], 15)), function(nm) {
    list(term = gsub("_", " ", nm), count = as.integer(corpus_term_totals[[nm]]))
  })

  scored <- raw_df %>%
    left_join(pred_df, by = "SpeechID") %>%
    left_join(handcoded, by = "SpeechID") %>%
    mutate(
      candidate = candidate_name,
      date_iso = format(Date, "%Y-%m-%d"),
      total_words = as.integer(ntoken(toks_clean)),
      antagonism_count = as.integer(dict_counts$antagonistic),
      antagonism_pct = round((antagonism_count / total_words) * 100, 3),
      excerpt = str_squish(str_sub(CleanText, 1, 550))
    )

  speeches_list <- lapply(seq_len(nrow(scored)), function(i) {
    r <- scored[i, ]
    list(
      id = r$SpeechID,
      candidate = r$candidate,
      date = r$date_iso,
      title = r$SpeechTitle,
      url = r$SpeechURL,
      summary = ifelse(is.na(r$Summary), "", r$Summary),
      excerpt = r$excerpt,
      total_words = r$total_words,
      antagonism_count = r$antagonism_count,
      antagonism_pct = r$antagonism_pct,
      llm_label = ifelse(is.na(r$llm_label), "Unclassified", r$llm_label),
      llm_binary = if (is.na(r$llm_binary)) NULL else r$llm_binary,
      human_label = ifelse(is.na(r$human_label), "", r$human_label),
      top_terms = top_terms_per_doc[[i]]
    )
  })

  # OLS trendline points for the frontend
  m_pct <- lm(antagonism_pct ~ as.numeric(Date), data = scored)
  pred_pct <- predict(m_pct)

  llm_valid <- scored %>% filter(!is.na(llm_binary))
  m_llm <- lm(llm_binary ~ as.numeric(Date), data = llm_valid)
  pred_llm <- predict(m_llm)

  list(
    speeches = speeches_list,
    top_terms = top_corpus_terms,
    stats = list(
      n_speeches = nrow(scored),
      n_llm_classified = nrow(llm_valid),
      hyper_count = sum(llm_valid$llm_binary == 1),
      hypo_count = sum(llm_valid$llm_binary == 0),
      mean_count = round(mean(scored$antagonism_count), 2),
      mean_pct = round(mean(scored$antagonism_pct), 3),
      ols_pct_p = signif(summary(m_pct)$coefficients[2, 4], 3),
      ols_pct_r2 = round(summary(m_pct)$r.squared, 3)
    )
  )
}

trump_res <- process_candidate(
  "data/raw/trump_speeches.csv",
  "data/predictions/trump_llm_predictions.csv",
  "Donald Trump",
  "llm_what"
)

biden_res <- process_candidate(
  "data/raw/biden_speeches.csv",
  "data/predictions/biden_llm_predictions.csv",
  "Joe Biden",
  "llm_what1"
)

payload <- list(
  generated_at = format(Sys.time(), "%Y-%m-%d"),
  reliability = list(
    sample_size = 100,
    raters = 2,
    krippendorff_alpha = 0.704,
    exact_agreement_pct = 86
  ),
  validation = list(
    trump = list(
      n = 50, accuracy = 0.620, precision = 0.591, recall = 0.963, f1 = 0.732,
      matrix = list(tn = 5, fp = 18, fn = 1, tp = 26)
    ),
    biden = list(
      n = 50, accuracy = 0.500, precision = 0.405, recall = 0.833, f1 = 0.546,
      matrix = list(tn = 10, fp = 22, fn = 3, tp = 15)
    )
  ),
  summary = list(
    trump = trump_res$stats,
    biden = biden_res$stats
  ),
  top_terms = list(
    trump = trump_res$top_terms,
    biden = biden_res$top_terms
  ),
  speeches = c(trump_res$speeches, biden_res$speeches)
)

dir.create("docs/data", recursive = TRUE, showWarnings = FALSE)
write_json(payload, "docs/data/dashboard_data.json", auto_unbox = TRUE, pretty = FALSE)
cat("Exported docs/data/dashboard_data.json (", length(payload$speeches), "speeches )\n")
