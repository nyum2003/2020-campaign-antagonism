# 04_visualizations.R
# Generates clean, publication-ready figures in outputs/figures/ from the LLM predictions,
# dictionary density scores, and memo validation benchmarks.

library(readr)
library(dplyr)
library(lubridate)
library(ggplot2)

dir.create("outputs/figures", recursive = TRUE, showWarnings = FALSE)

# 1. LLM Hyper-Antagonism Trends Over Time (Trump vs. Biden)
trump_pred <- read_csv("data/predictions/trump_llm_predictions.csv", show_col_types = FALSE) %>%
  filter(!is.na(SpeechID), !is.na(llm_hyper_or_hypo1)) %>%
  mutate(Date = mdy(Date), Candidate = "Donald Trump") %>%
  filter(!is.na(Date)) %>%
  select(SpeechID, Candidate, Date, llm_hyper_or_hypo1)

biden_pred <- read_csv("data/predictions/biden_llm_predictions.csv", show_col_types = FALSE) %>%
  filter(!is.na(SpeechID), !is.na(llm_hyper_or_hypo1)) %>%
  mutate(Date = mdy(Date), Candidate = "Joe Biden") %>%
  filter(!is.na(Date)) %>%
  select(SpeechID, Candidate, Date, llm_hyper_or_hypo1)

llm_all <- bind_rows(trump_pred, biden_pred) %>%
  mutate(Candidate = factor(Candidate, levels = c("Donald Trump", "Joe Biden")))

p_llm <- ggplot(llm_all, aes(x = Date, y = llm_hyper_or_hypo1, color = Candidate)) +
  geom_jitter(height = 0.03, width = 0, size = 2.4, alpha = 0.65) +
  geom_smooth(method = "lm", se = TRUE, linewidth = 1) +
  facet_wrap(~ Candidate, ncol = 2) +
  scale_color_manual(values = c("Donald Trump" = "#C83E37", "Joe Biden" = "#2B5B84")) +
  scale_x_date(date_labels = "%b %Y", date_breaks = "4 months") +
  scale_y_continuous(breaks = c(0, 0.25, 0.5, 0.75, 1)) +
  coord_cartesian(ylim = c(-0.06, 1.08)) +
  theme_minimal(base_size = 12) +
  theme(
    legend.position = "none",
    plot.title = element_text(face = "bold"),
    strip.text = element_text(face = "bold", size = 12),
    axis.text.x = element_text(angle = 30, hjust = 1)
  ) +
  labs(
    title = "Escalation of Hyper-Antagonistic Rhetoric Over Time (2019-2021)",
    subtitle = paste0(
      "Gemini 2.0 Flash speech classification (1 = Hyper, 0 = Hypo) | Trump N = ",
      nrow(trump_pred), ", Biden N = ", nrow(biden_pred)
    ),
    x = "Speech Date",
    y = "Probability of Hyper-Antagonistic Speech",
    caption = "Source: C-SPAN 2020 Presidential Campaign Corpus"
  )

ggsave("outputs/figures/llm_antagonism_trends.png", p_llm, width = 11, height = 5.2, dpi = 300, bg = "white")

# 2. Dictionary Antagonism Density (%) Over Time
dict_path <- "outputs/tables/dictionary_antagonism_scores.csv"
if (file.exists(dict_path)) {
  dict_df <- read_csv(dict_path, show_col_types = FALSE) %>%
    mutate(
      Candidate = recode(Candidate, "Trump" = "Donald Trump", "Biden" = "Joe Biden"),
      Candidate = factor(Candidate, levels = c("Donald Trump", "Joe Biden"))
    )

  p_dict <- ggplot(dict_df, aes(x = Date, y = antagonism_pct, color = Candidate)) +
    geom_point(size = 2.2, alpha = 0.65) +
    geom_smooth(method = "lm", se = TRUE, linewidth = 1) +
    facet_wrap(~ Candidate, ncol = 2) +
    scale_color_manual(values = c("Donald Trump" = "#C83E37", "Joe Biden" = "#2B5B84")) +
    scale_x_date(date_labels = "%b %Y", date_breaks = "4 months") +
    theme_minimal(base_size = 12) +
    theme(
      legend.position = "none",
      plot.title = element_text(face = "bold"),
      strip.text = element_text(face = "bold", size = 12),
      axis.text.x = element_text(angle = 30, hjust = 1)
    ) +
    labs(
      title = "Antagonistic Keyword Density Over Time (Custom quanteda Dictionary)",
      subtitle = "Percentage of speech tokens matching the 52-term antagonistic lexicon",
      x = "Speech Date",
      y = "Antagonistic Keywords (% of Total Words)",
      caption = "Source: C-SPAN 2020 Presidential Campaign Corpus"
    )

  ggsave("outputs/figures/dictionary_antagonism_density.png", p_dict, width = 11, height = 5.2, dpi = 300, bg = "white")
}

# 3. LLM Validation Benchmark Chart (from POLI 176 Memo Confusion Matrices)
val_df <- tibble::tribble(
  ~Candidate,     ~Metric,     ~Score,
  "Donald Trump", "Accuracy",  0.6200,
  "Donald Trump", "Precision", 0.5909,
  "Donald Trump", "Recall",    0.9630,
  "Donald Trump", "F1 Score",  0.7324,
  "Joe Biden",    "Accuracy",  0.5000,
  "Joe Biden",    "Precision", 0.4054,
  "Joe Biden",    "Recall",    0.8333,
  "Joe Biden",    "F1 Score",  0.5455
) %>%
  mutate(
    Metric = factor(Metric, levels = c("Accuracy", "Precision", "Recall", "F1 Score")),
    Candidate = factor(Candidate, levels = c("Donald Trump", "Joe Biden"))
  )

p_val <- ggplot(val_df, aes(x = Metric, y = Score, fill = Candidate)) +
  geom_col(position = position_dodge(width = 0.72), width = 0.62) +
  geom_text(
    aes(label = sprintf("%.2f", Score)),
    position = position_dodge(width = 0.72),
    vjust = -0.45,
    size = 3.6,
    fontface = "bold"
  ) +
  scale_fill_manual(values = c("Donald Trump" = "#C83E37", "Joe Biden" = "#2B5B84")) +
  scale_y_continuous(limits = c(0, 1.08), breaks = seq(0, 1, 0.2)) +
  theme_minimal(base_size = 12) +
  theme(
    plot.title = element_text(face = "bold"),
    legend.position = "top"
  ) +
  labs(
    title = "Gemini 2.0 Flash Validation Against Human Hand-Coding (N = 50 per Candidate)",
    subtitle = "High recall across both candidates; lower precision reflects LLM over-prediction of hyper-antagonism",
    x = NULL,
    y = "Score",
    fill = NULL,
    caption = "Human intercoder reliability: Krippendorff's alpha = 0.704 (2 raters)"
  )

ggsave("outputs/figures/llm_validation_metrics.png", p_val, width = 9.5, height = 5.2, dpi = 300, bg = "white")
cat("Saved figures to outputs/figures/\n")
