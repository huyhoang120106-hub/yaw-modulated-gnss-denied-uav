# Skills of this repository

Installed 2026-11-28 at the user's request from K-Dense-AI/scientific-agent-skills
(https://github.com/K-Dense-AI/scientific-agent-skills, commit c21d13b3cc2894680229ba9959a53281acb9200e,
MIT licence: `LICENSE-K-Dense.md`). Only the skills that fit this project were taken (20 of 177); the
biology, chemistry and medicine skills were left out. Every SKILL.md and script was reviewed before
installation: no hidden instruction or harmful command; the network calls are to scholarly APIs
(OpenAlex, arXiv, Crossref, PubMed) and, only with an OPENROUTER_API_KEY, an AI image service
(literature-review's schematic scripts).

**Precedence: `CLAUDE.md` wins.** Where a skill disagrees with this repository's rules, the repository
rules apply: MATLAB R2022b and no later functions (the matlab skill is written for R2026a), Octave
compatibility for `analysis/` and `checks/`, script-based tests without local functions, SI / NED /
Hamilton quaternions, parameters in the struct `p` with source tags, criteria and scripts committed before
any run, results never committed.

| group | skills |
|---|---|
| code, numerics | matlab, sympy, uncertainty-and-units |
| statistics, experiments | statistical-analysis, statistical-power, experimental-design |
| machine learning | scikit-learn, pytorch-lightning, stable-baselines3 (reinforcement learning), aeon (time series) |
| figures | scientific-visualization, matplotlib |
| literature, citations | literature-review, paper-lookup, citation-management |
| writing, review | scientific-writing, venue-templates, peer-review, scientific-critical-thinking, hypothesis-generation |
| planning, debugging, verification | writing-plans, systematic-debugging, verification-before-completion (Superpowers, below) |

## From Superpowers (obra/superpowers)

`systematic-debugging`, `verification-before-completion` and `writing-plans`, installed 2026-11-28 at the user's
request from https://github.com/obra/superpowers (commit 22f0b463e7a5e579904dd6211a520321035526f7, MIT licence:
`LICENSE-superpowers.md`). Read in full, with their supporting files: no hidden instruction or harmful command.
They replace `debugging-and-error-recovery` (addyosmani/agent-skills, removed the same day so that two debugging
skills do not compete). The other 12 Superpowers skills were not installed; references to them (executing-plans,
subagent-driven-development, using-git-worktrees, test-driven-development) do not apply here.

How they apply in this repository (CLAUDE.md wins on any conflict):
- **systematic-debugging:** its four phases are this project's root-cause rule. Its "failing test" is a test in
  `tests/`, a check, or an Octave pilot that reproduces the fault. On a check that FAILs, CLAUDE.md holds: hypotheses
  only, the next step goes to the user. Its "3 failed fixes -> question the design" step goes to the user too.
- **verification-before-completion:** the evidence is the repository's own commands (`runtests('tests')`,
  `check_phaseN`, the Octave pilot, the summary's output); a result reported to the user quotes the numbers it
  rests on.
- **writing-plans:** a plan here is a stage's criteria file (`analysis/staged/<...>/<STAGE>_criteria.md`), written
  and committed before any run; its tasks are code, tests, pilot and the run, not a test-commit loop per step. No
  subagent execution (the plan is executed in the session); plans are not saved under `docs/superpowers/`.

## project-map (this repository's own skill, 2026-11-28)

**What it is.** Written for this project at the user's request. A new session reads `analysis/PROJECT_MAP.md` first, a one-page map with a stage diagram, the key numbers, file pointers and the next action, instead of re-reading the whole history.

**Keeping it current.** The map is updated in the same commit as any result, decision or stage change.

## Research kit rk-* (2026-11-29, written for all of the user's research projects)

**Origin.** `research-kit/` holds the source. It is installed here with `bash research-kit/install.sh . analysis`. It adapts the five mechanisms of AutoResearchClaw (arXiv:2605.20025, MIT; no code copied): debate, Pivot / Refine, verifiable reporting, human gates and cross-run lessons.

**Skills:**
- `rk-research-workflow` (the loop);
- `rk-debate`;
- `rk-verify` (scripts `verify_numbers.py`, `verify_citations.py`);
- `rk-gates`;
- `rk-lessons` (`analysis/LESSONS.jsonl`);
- `rk-project-map`. In this repository the project-specific `project-map` skill and `analysis/PROJECT_MAP.md` are the instance.

**Precedence.** CLAUDE.md wins on any conflict.
