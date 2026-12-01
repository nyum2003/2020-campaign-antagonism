# 01_intercoder_reliability.R
# Evaluates human intercoder reliability (Krippendorff's alpha) on the
# 100-speech hand-coded sample (50 Trump, 50 Biden) and saves summary tables.

library(readr)
library(dplyr)
library(irr)

handcoded_raw <- read_csv("data/handcoded/handcoding_sample.csv", show_col_types = FALSE)

# Remove trailing blank rows if present
handcoded <- handcoded_raw %>%
  filter(!is.na(SpeechID), !is.na(N_Handcoding), !is.na(J_Handcoding)) %>%
  mutate(
    JN_antagonistic = ifelse(N_Handcoding == 1 | J_Handcoding == 1, 1L, 0L)
  )

cat("=== Hand-Coded Sample Overview ===\n")
cat("Valid coded speeches:", nrow(handcoded), "\n\n")
print(table(Candidate = handcoded$POTUS, Combined_Label = handcoded$JN_antagonistic))

cat("\n=== Coder Agreement Contingency Table (N vs. J) ===\n")
print(table(Coder_N = handcoded$N_Handcoding, Coder_J = handcoded$J_Handcoding))

cat("\n=== Krippendorff's Alpha (Nominal) ===\n")
alpha_res <- kripp.alpha(t(handcoded[, c("N_Handcoding", "J_Handcoding")]), method = "nominal")
print(alpha_res)

# Export summary table
dir.create("outputs/tables", recursive = TRUE, showWarnings = FALSE)
summary_tbl <- handcoded %>%
  group_by(POTUS) %>%
  summarise(
    n_speeches = n(),
    coder_n_hyper = sum(N_Handcoding == 1),
    coder_j_hyper = sum(J_Handcoding == 1),
    union_hyper = sum(JN_antagonistic == 1),
    union_hyper_pct = round(mean(JN_antagonistic) * 100, 1),
    exact_agreement_pct = round(mean(N_Handcoding == J_Handcoding) * 100, 1),
    .groups = "drop"
  )

write_csv(summary_tbl, "outputs/tables/intercoder_summary.csv")
cat("\nSaved summary to outputs/tables/intercoder_summary.csv\n")
