# Audit: the known-t_loss assumption (H1) and the WP-S pilot

Read-only audit of 2026-10-27. Nothing was run. Sources:
- `analysis/wps_pilot.md` and `analysis/decision_criterion_wps.md`;
- the code in `experiments/wps/`, `excitation/yaw_policy.m` and
  `experiments/wpc2/wpc2_scenario.m`.

"H1" here is the WP-C2 scenario: yaw sweeps from t_loss − 48 s. It is not hypothesis
H1 of `PLAN.md` (yaw sweeps make b_a observable); the two only share the name.

## 1. What P1 does

Code: `wps_heading.m` (kind 'P1'), `yaw_policy.m` ('alternating'), and `wps_params.m`.

**Before the loss is detected (t < t_det):**
- The heading is held at ψ₀: no sweeps, and the figure-eight heading manoeuvre is
  also held at ψ₀ (`wps_simulate.m`, base path).
- The cost table confirms it: duty before loss 0 %, 0 rev/h.

**Detection.** t_det is the first missing GNSS epoch, at most 0.2 s after t_loss (GNSS
at 5 Hz). P1 does not read t_loss.

**From t_det to the end of the flight (t_loss + 120 s): continuous alternating sweeps.**
- **Amplitude:** ±180° (`s.yaw_amp = p.yaw.amp`).
- **Rate:** 30 °/s (`s.yaw_rate = p.yaw.rate`).
- **Shape:** a triangle wave ψ₀ → +180° → −180° → ψ₀, period 4 · 180/30 = **24 s**,
  zero net rotation per period. Each period turns 720° (2 rev).
- **Yes, it sweeps for the whole outage:** 120 s = 5 periods, **10 rev**, matching
  the cost table ("rotation after loss 10.0 rev"). The sweep is never stopped or
  limited.
- The same post-loss sweep is used by P2, P3, P4 and H1. Only P0 holds ψ₀.

**Provenance.** The amplitude and rate are `ASSUMPTION: PLAN.md` in
`params_default.m`. They were not swept in WP-S. Under the 2026-10-26 rule they would
need a RANGE.

**Pilot result (50 seeds).** P1 is the worst realistic policy:

| level | E0 at 120 s, P1 vs P0 | A1 at 120 s, P1 vs P0 |
|---|---|---|
| G1 | 455 vs 163 m (−180 %) | 185 vs 148 m (−25 %, CI includes 0) |
| G2 | 434 vs 136 m (−219 %) | 188 vs 135 m (−39 %) |

## 2. Did the pilot run Part C? Yes, but not with a policy that is blind to t_loss

**The Part C pilot used P4_15, the chosen policy.** P4 reads t_loss.
- It sweeps from t_loss − 15 s, on a warning that is **perfect**: always exactly 15 s
  early, never missed, never false (criterion line 123; `wps_heading.m`: "Only P4 and
  H1 read t_loss before t_det").
- So P4_15 is H1 with a 15 s lead instead of 48 s: still an oracle on the timing.
- **No Part C was run with P0, P1, P2 or P3**, the policies that do not know t_loss.

**Why P4_15 was chosen.**
- The best score is P2_120 (0.877). P2_60, P3, P4_15 and P4_30 tie with it.
- The lowest rotation before t_det among these is P4_15 (14.5 rev/h).
- **Without P4** (no sourced warning model), the same rule picks **P2_120** (46.1 rev/h,
  against P2_60 at 103.7 and P3 at 100).

**Part C pilot numbers.** Policy P4_15, A1, σ_u = 1.5 m/s; 50 development seeds
70201–70250, 50 fresh seeds 70501–70550.
- **Not the WP-T3 procedure:**
  - k(t) is rank 50 of 50 (WP-T3: rank 298 of 300);
  - with 50 fresh seeds the CP rule needs 50/50.

| cell | fresh coverage 60 s / 120 s | CP rule | T_safe(50 m), median [IQR] | false confidence, seeds (share of continue points) |
|---|---|---|---|---|
| G1 | 50/50 / 49/50 | no | 13 s [12, 13] | 0 % at every width |
| G0 | 49/50 / 45/50 | no | 37 s [37, 38] | 2 % at 15 and 30 m (0.13, 0.29 %); 4 % (0.43 %) at 50 m |
| G2 | 50/50 / 50/50 | yes | 12 s [12, 13] | 0 % at every width |

- **1 of 3 cells pass.** None is censored.
- The H1 values (WP-T3) were 18 / 18 / 39 s; the WP-T3 G1 figure is at σ_u = 1.5 m/s.
- **Part E** (landing) and the lessons_2d T_safe line reuse this P4_15 k(t), so they
  carry the same perfect-warning caveat.

## 3. Results that use H1 (known t_loss): label "best-case, re-run"

"Best-case" means best-case **timing**, not necessarily the lowest error. In the WP-S
pilot, H1 is beaten by P3 in G1 E0 (97 vs 149 m at 120 s) and by P2_120 in G1 A1
(112 vs 116 m).

### A. H1 or its precursor (sweeps before a known t_loss): label "best-case, re-run"

| report | result that uses H1 | correction note |
|---|---|---|
| `analysis/consistency_wpc2.md` (WP-C2) | Part 1 H1 case: b_a at t_loss 0.268 → 0.053 m/s²; errors 68.3 / 173.1 m vs 78.4 / 190.1 m; NEES share 52 %; "H1 is the only helpful change" and the combination HC = H1 | yes |
| `analysis/overbound_wpc3.md` (WP-C3) | everything: k(t) knots 1.153 … 1.324; coverage 95.0 / 95.5 % on 200 fresh seeds; T_safe(50 m) ≈ 20 s; false confidence 1–4 %; H1 vs E0 | yes |
| `analysis/regime_map_wpt.md` (WP-T) | everything: 9-cell map, 1 + 3 of 9 pass; T_safe(50 m) G1 44 / 25 / 19 / 14 s, G0 61 / 43 / 42 / 42 s, G2 19 s; false confidence | yes |
| `analysis/wpt2.md` (WP-T2) | Part 1: robust k(t), 5 of 9 pass, T_safe. Part 2: yaw contribution H1 vs fixed heading F (A1 −17–19 % at 120 s, E0 32–56 %). Part 3: G2 diagnosis (H1 vs E0, H4a) | yes |
| `analysis/wpt3.md` (WP-T3) | Part 1: A1h vs A1 vs E0 (scenario H1). Part 2: rank-298 overbound, 9 of 9 pass; T_safe(50 m) G0 50 / 40 / 39 / 39 s, G1 37 / 23 / 18 / 11 s, G2 18 s | yes |
| `analysis/wps_pilot.md` (WP-S pilot) | rows "H1", "H1 fraction" columns, Part D "H1 (known t_loss)" rows | labelled "known t_loss"; reference only |
| `analysis/lessons_2d.md` | "old H1 best case −22 %", "old H1 values 18 / 18 / 39 s" | labelled best-case |
| `figures/fig_wpt_tsafe.m` | default method 'H1' (T_safe figures of WP-T, WP-T2, WP-T3) | no: the figure title says only "H1" |
| `experiments/diagnostics_gate2/` (results only, no analysis report) | D2 and D3: sweeps over the last 2 periods before t_loss (known t_loss), and the wind non-stationarity sweep / regime map run on the D2 setup | no |
| `analysis/decision_criterion_wpc3.md`, `_wpt.md`, `_wpt2.md`, `_wpt3.md` | the criteria define their method as H1 | criteria are not edited; the reports above carry the note |

### B. Perfect warning (P4): "warning oracle, re-run with a warning model or with P2_120"

| report | result |
|---|---|
| `analysis/wps_pilot.md` | Part A rows P4_5 / P4_15 / P4_30; the choice of P4_15; Part B (P4_15 rows); Part C (all); Part D "chosen" rows; Part E (all variants are P4_15) |
| `analysis/lessons_2d.md` | statements built on P4_15: T_safe G1 13 s, G2 12 s, G0 37 s; "landing −45 %"; the Part B magnetometer rows with P4_15 |

### C. Not H1 (no sweep before the loss) but t_loss fixed and known at the instant of loss

These are Phase 2 / Gate 2, WP1 / WP1b (PCRB), WP-R, WP-G, WP-C, the WP-C2 cases
base / H2–H5 (including the WP-C2 Part 2 overbound, configuration H2), and Gate 2 D0,
D1, D4.
- **Timing.** Post-loss sweeps start exactly at t_loss rather than at t_det (≤ 0.2 s
  later). t_loss is the same in every seed, so the GNSS-phase length and manoeuvre
  phase never vary.
- **Effect.** This is not the H1 oracle and needs no "best-case" label for that reason.
  These results are post-loss-only sweeps, i.e. P1-type. WP-S showed P1 worse than P0
  under random t_loss. Re-check them with random t_loss before using them as
  headline numbers.

### Broken pointer

The correction notes in the six reports say "Results without this assumption:
`analysis/wps.md`". That file does not exist: the full WP-S runs were stopped. The
pilot is in `analysis/wps_pilot.md` and the lessons in `analysis/lessons_2d.md`. The
notes should point there; not edited in this audit.
