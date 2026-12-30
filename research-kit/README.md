# Research kit (for every research project)

**What it is.** A small set of Claude Code skills and scripts that bring the five mechanisms of AutoResearchClaw (arXiv:2605.20025) into day-to-day research with Claude. Their system is a stand-alone LLM pipeline; this kit runs the same ideas inside your sessions, under your project's own rules.

| mechanism (paper) | in the kit |
|---|---|
| One entry point instead of re-reading history | `rk-project-map`: a one-page `PROJECT_MAP.md`, read first, updated with every result |
| Multi-agent debate (§3.2) | `rk-debate`: Innovator / Pragmatist / Contrarian before a direction; Optimist / Skeptic / Methodologist after a result |
| Self-healing, Pivot / Refine (§3.3) | `rk-research-workflow`: the stage loop, with Proceed / Refine / Pivot after every result and failures recorded as evidence |
| Verifiable reporting (§3.4) | `rk-verify`: `verify_numbers.py` (every reported number traced to an output file) and `verify_citations.py` (Crossref / OpenAlex) |
| Human-in-the-loop, CoPilot best (§3.5, §4.4) | `rk-gates`: ask only at high-leverage decisions; adapt to the user's override pattern |
| Cross-run evolution (§3.6) | `rk-lessons`: `LESSONS.jsonl`, time-decayed weight s·exp(−ln2·Δt/T½), recalled at each stage |

**Not included:**
- Docker sandboxing and the autonomous paper writer. Your project's own run environment and rules apply.
- Automatic experiment code generation. Claude writes code with you as usual.

## Install into a project

```
bash research-kit/install.sh /path/to/project            # research dir defaults to <project>/research
```

Then:
1. paste `research/templates/CLAUDE_snippet.md` into the project's `CLAUDE.md`;
2. fill `research/PROJECT_MAP.md`.

Skills that already exist in the project are not overwritten.

## Use in a new project, in one line to Claude

"Dùng research kit: tạo bản đồ dự án, ghi tiêu chí trước khi chạy, kiểm số liệu và trích dẫn, tranh luận trước khi chốt, hỏi tôi ở các điểm quyết định."

## Self-test

`python3 research-kit/tests/test_kit.py` (offline). `verify_citations.py` needs network access.

**Keeping one copy for all projects.** For reuse across repositories, put this folder in its own repository (e.g. `research-kit`) and run `install.sh` from there, or publish it as a Claude Code plugin.
