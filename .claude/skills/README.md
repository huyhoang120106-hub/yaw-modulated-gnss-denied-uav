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
