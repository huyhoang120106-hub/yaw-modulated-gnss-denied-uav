# Codespaces (user, 2026-12-09: "dùng codespaces thay vì máy t")

The cloud workspace that replaces the user's own machine for everyday work on this repo: editing, Python analysis
(`experiments/ml/*.py`), quick Octave code checks (a few seconds, never flights), git, and the run helper
`ci/gh_sim.sh`. Open it from the repo page: Code → Codespaces → Create codespace on the working branch.

- Flights and Monte Carlo do NOT run here: they run on GitHub Actions (`.github/workflows/sim.yml`, skill `gh-sim`,
  MATLAB R2022b, free for this public repo). MATLAB itself is not installed here (it needs a licence; the Actions
  runners give it free for public repos).
- Large files (`results/`, `refs/pdf/`) stay out of git as always; tables come from a run with
  `ci/gh_sim.sh fetch <run id> <dir>`.
- Stop the codespace when done (it counts against the monthly free hours of the plan).
