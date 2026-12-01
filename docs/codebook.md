# Coding Protocol & Operational Codebook

## Unit of Analysis
- **Unit:** Individual campaign speech (`CleanText` column) from the C-SPAN 2020 Presidential Campaign Corpus (January 2019 – January 2021).
- **Binary Label:**
  - `1` (**Hyper-Antagonistic**): Hostile, demeaning, or insulting attacks on political opponents dominate the speech's theme.
  - `0` (**Hypo-Antagonistic**): The speech focuses primarily on policy, accomplishments, unity, or crowd interaction; any attacks remain infrequent or secondary.

## Definition of an Antagonistic Statement
A phrase or sentence is coded as antagonistic if it:
1. Uses emotionally charged, contentious, depreciative, or insulting language directed at a political opponent or opposing candidate.
2. Attacks or mocks an opponent's character, competence, honesty, or legitimacy.
3. Promotes hostile discourse rather than civil, policy-based disagreement.

### Indicative Lexicon (52 Terms / Patterns)
```text
corrupt, criminal, liar, lie, lying, fraud, cheat, shame, disgrace, betray,
hypocrit*, dishonest, evil, horrid, idiot, stupid, rigged, stolen, sham, hoax,
witch hunt, coup, fake news, regime, ego, egotistical, terrible, bad, crybaby,
sad, radical, socialist, marxist, extremist, mob, anarchist, fascist, racist,
islamist, terror, terrorist, mental, senile, sleepy, crazy, unhinged,
incompetent, weak, puppet, worst, old, basement
```

### Antagonistic Clusters
- An **antagonistic cluster** is a run-on sequence of ~5+ consecutive antagonistic statements targeting an opponent in a single stretch of a speech.

## Candidate-Specific Thresholds
Because Donald Trump and Joe Biden differ sharply in baseline speech length and rhetorical style, thresholds were calibrated separately to capture meaningful within-candidate escalation over time:

| Candidate | Hyper-Antagonistic (`1`) Threshold | Hypo-Antagonistic (`0`) Criteria | Notes |
|---|---|---|---|
| **Donald Trump** | > 50 antagonistic statements (or > 7 insult clusters) | < 50 statements, < 7 clusters, or speech dominated by policy, accomplishments, or rally hype | Revised upward from an initial 30-statement threshold after accounting for frequent negation (`"not"`) and Lexicoder baselines. |
| **Joe Biden** | > 5–8 antagonistic statements (`> 5`–`7` in codebook; `> 8` in final LLM prompt) | Below threshold and dominated by policy, accomplishments, or positive appeals | Calibrated to Biden's lower baseline rate of direct personal attacks (`mean = 3.75` lexicon hits per speech vs. `33.04` for Trump). |

## Intercoder Reliability Iteration
- **Initial pass:** Krippendorff's α = `0.57` (broad definitions caused disagreement on borderline policy-vs-personal fear appeals).
- **Revised pass (`data/handcoded/handcoding_sample.csv`):** After refining the codebook and adding concrete examples, two coders (`N_Handcoding`, `J_Handcoding`) independently labeled 100 speeches (50 Trump, 50 Biden), achieving **86% exact agreement** and **Krippendorff's α = `0.704`**.
