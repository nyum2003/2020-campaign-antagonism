# Escalation of Antagonistic Rhetoric in the 2020 U.S. Presidential Race

[![Language: R](https://img.shields.io/badge/Language-R%204.5-276DC3.svg)](https://www.r-project.org/)
[![NLP: quanteda](https://img.shields.io/badge/NLP-quanteda-blueviolet.svg)](https://quanteda.io/)
[![LLM: Gemini 2.0 Flash](https://img.shields.io/badge/LLM-Gemini%202.0%20Flash-4285F4.svg)](https://ai.google.dev/)
[![Live Dashboard](https://img.shields.io/badge/Live%20Demo-Interactive%20Dashboard-0f172a.svg)](https://nyum2003.github.io/2020-campaign-antagonism/)

**[Explore the Live Interactive Dashboard →](https://nyum2003.github.io/2020-campaign-antagonism/)** · **[Read the Full Research Paper (PDF) →](docs/research_paper.pdf)**

A computational political text analysis project (**POLI 176**) examining whether hostile and performative attacks (*hyper-antagonistic* rhetoric) escalated between **Donald Trump** and **Joe Biden** from the 2019 primaries through the 2020 general election and early January 2021.

**Authors:** Nolan Yumiaco & Joseph Rene Navarro  
**Course:** POLI 176 — Text as Data (Professor Margaret Roberts)

---

## Research Question & Motivation

> *Did the use of antagonistic statements increase or decrease for Donald Trump and Joe Biden as the 2020 presidential race shifted from the primaries (2019) through the General Election (November 2020)?*

Building on political communication and polarization measurement frameworks (Mayhew, 1974; Poole & Rosenthal, 1997; Grimmer et al., 2022), we operationalized speech-level hostility into a binary typology—**Hyper-Antagonistic (`1`)** vs. **Hypo-Antagonistic (`0`)**—using candidate-specific thresholds calibrated to each speaker's rhetorical baseline. See [docs/codebook.md](docs/codebook.md) for the full coding protocol.

---

## Methodology Pipeline

1. **Human Hand-Coding & Intercoder Reliability (`R/01_intercoder_reliability.R`)**
   - Sampled **100 C-SPAN campaign speeches** (50 Trump, 50 Biden) in `data/handcoded/handcoding_sample.csv`.
   - Two human coders independently labeled each speech; revising the codebook improved reliability from an initial Krippendorff's α of `0.57` to **`0.704`** (`86%` exact agreement for both candidates).
2. **LLM Classification & Validation (`R/02_llm_classification.R`)**
   - Engineered candidate-specific rubric prompts for **Gemini 2.0 Flash** (`ellmer::chat_google_gemini`) with explicit inclusion/exclusion rules, insult-cluster criteria, and thresholds.
   - Validated LLM predictions against the 100-speech human-coded benchmark using `caret::confusionMatrix`, then classified the full C-SPAN corpora (`data/predictions/`).
3. **Dictionary Analysis & OLS Regression (`R/03_dictionary_regression.R`)**
   - Built a custom **52-term antagonistic lexicon** in `quanteda` to measure raw keyword counts and token-normalized density (`antagonism_pct`) per speech, modeling trends over time with OLS (`lm`).
4. **Visualization (`R/04_visualizations.R`)**
   - Exports comparison plots for LLM probabilities, validation benchmarks, and dictionary density trends into `outputs/figures/`.

---

## Key Findings

### 1. Both Models Show Escalation—Sharper for Trump, Modest for Biden
![Escalation of Hyper-Antagonistic Rhetoric Over Time](outputs/figures/llm_antagonism_trends.png)

- **Gemini 2.0 Flash Classification:** Across the corpus, `87 / 98` classified Trump speeches (`88.8%`) and `82 / 119` Biden speeches (`68.9%`) were labeled hyper-antagonistic (with 3 Biden speeches labeled `Neutral` and mapped to `0`). Both candidates display positive linear trends over time, with Trump's hyper-antagonism rising sharply from early 2019 into late 2020.

### 2. Custom Dictionary Robustness Check (`quanteda` + OLS)
![Antagonistic Keyword Density Over Time](outputs/figures/dictionary_antagonism_density.png)

| Candidate | Speeches (`N`) | Mean Lexicon Hits / Speech | Mean Density (`%` of Words) | OLS Slope (`%` / Day) | *p*-value |
|---|---:|---:|---:|---:|---:|
| **Donald Trump** | 97 | 33.04 | 0.566% | `+0.000222` | **`0.0083`** (`**`) |
| **Joe Biden** | 106 | 3.75 | 0.147% | `+0.000044` | `0.521` (n.s.) |

- **Trump** used nearly **9x as many** antagonistic lexicon terms per speech as Biden on average (`33.04` vs. `3.75`) and showed a statistically significant upward trend in antagonistic word density (`p = 0.0083`, R² = `0.071`).
- **Biden** remained substantially lower in overall antagonistic density (`0.147%`) with only a slight, statistically non-significant upward slope (`p = 0.521`).

### 3. LLM Validation & Honest Error Analysis
![Gemini 2.0 Flash Validation Metrics](outputs/figures/llm_validation_metrics.png)

| Candidate | Accuracy | Precision | Recall | F1 Score | Balanced Accuracy |
|---|---:|---:|---:|---:|---:|
| **Donald Trump** (`N = 50`) | `0.620` | `0.591` | `0.963` | `0.732` | `0.590` |
| **Joe Biden** (`N = 50`) | `0.500` | `0.405` | `0.833` | `0.546` | `0.573` |

**Why Precision Lagged Behind Recall:**
- **Over-prediction of Hyper-Antagonism:** Gemini 2.0 Flash achieved high recall (`96.3%` for Trump, `83.3%` for Biden) but frequently flagged borderline speeches containing strong policy critique or negated phrases (e.g., `"not"`) as hyper-antagonistic (`18` false positives for Trump, `22` for Biden).
- **Takeaway:** Zero-shot/rubric prompting is strong for **high-recall screening**, but subjective political tone classification still benefits from human validation and complementary lexicon/statistical checks.

---

## Repository Structure

```text
├── 2020-campaign-antagonism.Rproj
├── README.md
├── .gitignore
├── .Renviron.example
├── R/
│   ├── 01_intercoder_reliability.R   # Krippendorff's alpha & human coding summary
│   ├── 02_llm_classification.R       # Gemini 2.0 Flash prompt pipeline & validation
│   ├── 03_dictionary_regression.R    # quanteda 52-term lexicon & OLS regressions
│   ├── 04_visualizations.R           # Generates all PNG figures in outputs/figures/
│   └── 05_export_dashboard_data.R    # Exports JSON bundle for GitHub Pages dashboard
├── data/
│   ├── raw/                          # trump_speeches.csv, biden_speeches.csv
│   ├── handcoded/                    # handcoding_sample.csv (100 labeled speeches)
│   └── predictions/                  # Saved Gemini predictions (run without API key)
├── docs/
│   ├── index.html                    # Interactive GitHub Pages dashboard
│   ├── data/dashboard_data.json      # Pre-exported dashboard dataset
│   ├── research_paper.pdf            # Typeset 8-page LaTeX research paper
│   ├── research_paper.tex            # LaTeX source for the research paper
│   └── codebook.md                   # Operational definitions & thresholds
└── outputs/
    ├── figures/                      # Publication-ready PNG plots
    └── tables/                       # Intercoder & OLS regression CSV summaries
```

---

## Reproducing the Analysis

Open `2020-campaign-antagonism.Rproj` in RStudio (or run from the repository root):

```r
# Required packages
install.packages(c(
  "readr", "dplyr", "stringr", "lubridate", "ggplot2",
  "irr", "caret", "quanteda", "broom", "jsonlite", "ellmer"
))
```

1. **Reproduce reliability, dictionary regressions, figures, and dashboard JSON (no API key needed):**
   ```bash
   Rscript R/01_intercoder_reliability.R
   Rscript R/03_dictionary_regression.R
   Rscript R/04_visualizations.R
   Rscript R/05_export_dashboard_data.R
   ```
2. **Optional — Re-run live Gemini 2.0 Flash inference:**
   - Copy `.Renviron.example` to `.Renviron` and set your `GOOGLE_API_KEY`.
   - Run `Rscript R/02_llm_classification.R` (set `RUN_FULL_CORPUS <- TRUE` inside the script to overwrite saved corpus predictions).

---

## References
- Grimmer, J., Roberts, M. E., & Stewart, B. M. (2022). *Text as Data: A New Framework for Machine Learning and the Social Sciences*. Princeton University Press.
- Mayhew, D. R. (1974). *The Electoral Connection*. Yale University Press.
- Poole, K. T., & Rosenthal, H. (1997). *Congress: A Political-Economic History of Roll Call Voting*. Oxford University Press.
- C-SPAN Campaign 2020 Video Library (`c-span.org`).
