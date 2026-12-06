---
name: rk-verify
description: Use before any number or citation reaches the user, a report, a slide or a paper - checks every numeric claim against the run outputs (scripts/verify_numbers.py) and every reference against Crossref / OpenAlex (scripts/verify_citations.py)
---

# Verifiable reporting

Two integrity failures share one cause: plausible text with no grounding. These are fabricated or mistyped numbers, and hallucinated citations (AutoResearchClaw §3.4).

## Numbers

Every number in a report must come from an output file of a run: the summary's printed output, saved under the stage, e.g. `<STAGE>_output.txt`.

```
python3 <kit>/skills/rk-verify/scripts/verify_numbers.py REPORT.md OUTPUT1.txt [OUTPUT2.txt ...]
```

**What it does:**
- extracts every decimal number (and every integer at least `--min-int`, default 10) from the report;
- matches each one against the numbers in the outputs, allowing for rounding to the precision written (1.21 matches 1.2149);
- lists the unmatched ones.

**For each unmatched number, do one of:**
- point to the output that holds it, and add that file to the call;
- mark it as derived (a sum or a ratio of verified numbers), with the arithmetic written in the report;
- remove or correct it.

Dates, seeds, section numbers and parameter values from the criteria file can be listed in `--allow` or given as a file.

## Citations

```
python3 <kit>/skills/rk-verify/scripts/verify_citations.py refs.bib      # or a text file with one DOI per line
```

**How each entry is checked:**
- An entry with a DOI is resolved on Crossref. Its title (fuzzy match), year and first author's family name are compared with the entry.
- An entry without a DOI is searched on OpenAlex by title.
- Each entry is graded **VERIFIED**, **SUSPICIOUS** (found, but a field differs) or **NOT_FOUND**.

**Rules:**
- Only VERIFIED entries go into a paper.
- SUSPICIOUS entries are fixed by hand from the publisher's page.
- A reference known only from a search snippet is labelled as such and never cited as read.
- **Never add metadata (initials, pages, journal names) from memory.**
- **Privacy:** queries carry only the bibliographic fields. Never send the user's name or email. The scripts use a generic User-Agent.

## Before telling the user a finding

- State what the metric measures, in plain words, and its source file.
- If the claim goes beyond what was measured, say "not yet measured".
