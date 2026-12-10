"""Evaluate NXB-RUNUP. Usage: python runup_eval.py <csv dir> <out.md>

The user (2026-12-10): results are reported in the chat only, never stored in this repository; GitHub only runs it.
Criteria, fixed before the run:

# NXB-RUNUP — is the blind distance gained by a speed-matched run-up? (criteria, written before the run)

Date 2026-12-10. User: "chạy thẳng trên github của t" (after the review of the colleague's study
github.com/nxbnxb1/gnss-denied-uav-wind-relearn, commit 1115f16). Not a stage of this project's PLAN_v5: an outside
check, run on this repo's GitHub Actions. That code is checked out at run time and not copied here (it carries no
licence).

## Hypothesis (from reading their code, not yet tested)

Their run-up is flown at the blind speed and on the blind heading. With GNSS the filter then estimates
"wind" = true wind + (1 - k) x air velocity, where k = true drag / model drag (+-15 %, fixed in their filter). In the
blind leg at the same speed and heading this error cancels. If so, the speed match is what carries the distance,
and a run-up at another speed should lose much of it, but only when the drag model is wrong.

## Run

`experiments/nxb/runup_speed.py`: straight-on vehicle of their study (default filter, no AI, no pattern), Dryden wind
as their training flights (mean 0-7 m/s, intensity 0.3-1.5), 200 seeds (0-199), 120 s run-up with GNSS at
V_run in {5, 11} m/s, then blind on the same heading at V_blind in {5, 11} m/s (all four from copies of one state).
Every seed twice with the same draws: drag error as theirs ('err') and drag model exact ('exact'). Blind limit
900 s. Distances L_W until the true horizontal error first exceeds W/2, W = 20, 100, 200 m.

## Rule (CHECK; fixed before the run)

Primary W = 100 m (their main corridor). Per seed r = L100(run 5 -> blind 11) / L100(run 11 -> blind 11).

- CONFIRMED (speed-matched run-up absorbs the drag error): median r over seeds <= 0.85 in 'err' AND >= 0.95 in 'exact'.
- NOT THE DRAG MECHANISM: median r <= 0.85 in 'err' and < 0.95 in 'exact' (changing speed costs for another reason).
- NO EFFECT: median r > 0.85 in 'err'.

Reported, no verdict: the same ratio at W = 20 and 200 m; the reverse case L(run 11 -> blind 5) / L(run 5 -> blind 5);
speed scaling L(11 -> 11) / L(5 -> 5) and the time ratio t(11 -> 11) / t(5 -> 5) in both modes; bootstrap 95 %
intervals over seeds; censored share. Evaluator: `experiments/nxb/runup_eval.py`. Output: `RUNUP.md`.
On FAIL or an unexpected outcome: hypotheses only, then STOP.
"""
import glob
import sys

import numpy as np
import pandas as pd

d = pd.concat([pd.read_csv(f) for f in sorted(glob.glob(sys.argv[1] + "/*.csv"))], ignore_index=True)
rng = np.random.default_rng(0)


def piv(mode, W, col="L"):
    x = d[d["mode"] == mode].pivot_table(index="seed", columns=["v_run", "v_blind"], values=f"{col}{W}")
    return x


def med_ci(r):
    r = np.asarray(r)[np.isfinite(r)]
    b = [np.median(rng.choice(r, r.size)) for _ in range(2000)]
    return np.median(r), np.percentile(b, 2.5), np.percentile(b, 97.5), r.size


out = ["# NXB-RUNUP result (criteria: docstring of runup_eval.py)", "",
       f"legs {len(d)}, seeds {d.seed.nunique()}, censored share at W 200: {d.cens200.mean():.1%}", ""]
res = {}
out += ["| quantity | W | err: median [95 %] | exact: median [95 %] | n |", "|---|---|---|---|---|"]
for W in (100, 20, 200):
    for name, num, den, col in (("run 5 -> blind 11 / run 11 -> blind 11", (5.0, 11.0), (11.0, 11.0), "L"),
                                ("run 11 -> blind 5 / run 5 -> blind 5", (11.0, 5.0), (5.0, 5.0), "L"),
                                ("distance 11 -> 11 / 5 -> 5", (11.0, 11.0), (5.0, 5.0), "L"),
                                ("time 11 -> 11 / 5 -> 5", (11.0, 11.0), (5.0, 5.0), "t")):
        cells = []
        for mode in ("err", "exact"):
            p = piv(mode, W, col)
            m, lo, hi, n = med_ci(p[num] / p[den])
            res[(name, W, mode)] = m
            cells.append(f"{m:.3f} [{lo:.3f}, {hi:.3f}]")
        out.append(f"| {name} | {W} | {cells[0]} | {cells[1]} | {n} |")
re_, rx = res[("run 5 -> blind 11 / run 11 -> blind 11", 100, "err")], res[("run 5 -> blind 11 / run 11 -> blind 11", 100, "exact")]
if re_ > 0.85:
    v = "NO EFFECT"
elif rx >= 0.95:
    v = "CONFIRMED"
else:
    v = "NOT THE DRAG MECHANISM"
out += ["", f"**Verdict (W 100): {v}** (median r: err {re_:.3f}, exact {rx:.3f}; rule: err <= 0.85 and exact >= 0.95)"]
open(sys.argv[2], "w").write("\n".join(out) + "\n")
print("\n".join(out))
