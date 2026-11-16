# G3f criteria: E1h against the competitors, under the real coloured vibration

Committed as final with the code before any G3f flight beyond the pilot. It supersedes G3e, which was written for E1g under white vibration and was never flown beyond its pilot. The user, 2026-11-17: optimisation done (OHR: E1h near its ceiling at the typical vibration); compare now, also on the honest guaranteed safe distance ("làm đi").

## Flyers (each flies its own flight; closed loop; nothing of E1h lent to any competitor)

| id | flyer | as in |
|---|---|---|
| **E1h** | `e1h` | the user's estimator, final: E0-std + noise awareness (Δa statistic in R) + measured gust model (σ and τ, O2) + in-flight drag calibration held |
| E0 | `e0p` | PX4 manual (G3d) |
| A2 | `linc` | Abeywardena 2013 / Leishman 2014 (G3d) |
| Crocoll | `crc` | Crocoll, diss. KIT 2015 (G3e) |
| IAE-R, IAE-R(s), IAE-Q, IAE-Q(s) | `iaer`, `iaert`, `iaeq`, `iaeqt` | Mohamed & Schwarz 1999 / Mohamed 1999, both readings (G3e) |
| VB, VB(s) | `vb`, `vbt` | Särkkä & Nummenmaa 2009 / Särkkä & Hartikainen 2013, both readings (G3e) |

The competitors' sources, implementations and disclosed deviations are in `G3e_criteria.md`, unchanged. Their code is unchanged since the G3e smoke and bit-identity checks (`G3e_pilot.txt`).

## Flights (`g3f_cells`, `g3f_jobs`)

- Light, moderate × the real-vibration groups low / mid / high (V1, `data/README_vib.md`), `tdb2a`, G3d's path and branch.
- **Seeds: dev block E, 92401–92450.** New, never used for any tuning; their purpose (this comparison) is written here before use.
- 10 × 6 × 50 = **3000 flights** on the user's MATLAB (set `g3f`).

## Revisions after the pilot, before the large run (`G3f_pilot.txt`)

1. **Speed fault.**
   - In the pilot, IAE-Q(s) flew at about 14 m/s from the loss on (commanded 5 m/s), with its error below 7 m. The true-distance L* would reward a vehicle that does not fly the mission.
   - A flight whose true ground speed (median over the first 30 s after the loss) is more than 50 % off the commanded speed counts as a **loss of control at the loss**: L* = 0 and L̂ = 0, as G3d's loss of control before the loss. These are counted and printed per method.
2. **Part B fit size.**
   - A measured-vibration group with fewer than 10 usable fit flights (not censored, no loss of control) takes the method's pooled κ.
   - With no usable flight at all, the most cautious κ (the grid's end) is kept.

## A. Safe distance L* (`g3f_summary`; fixed now)

- L*_W as G3d (W = 20, 50 m). A loss of control before the loss gives L* = 0, floored at 1 m.
- Per core cell and W:
  - the **best competitor** is whichever of the nine competitor flyers has the largest median L*. Taking the best of the readings favours the competitors;
  - compute the paired HL ratio L*(E1h)/L*(best), with a 95 % CI.
- **DECISION G3f: PASS** if all of the following hold:
  - in **every decision cell** (mid and high vibration, the vibration of real healthy vehicles), the CI is **above 1 at both W**;
  - in the two **low-vibration cells**, E1h is **not below** the best (CI upper bound ≥ 1) at both W. A tie there is acceptable (user 2026-11-16: rare, "để nó hòa or thắng một ít cũng được");
  - no file is missing.
- Otherwise **FAIL**.

## B. Guaranteed safe distance L̂ (second decision; fixed now)

**What it measures:** how far each method can **promise** safety without lying more than 5 % of the time (G4's honesty kept; G4's median ≥ 0.7 shown unreachable by `g4_spread`, `decisions.md` 2026-11-17).

**The same calibration for every method.**
- Its own position covariance after the loss (`env.Pp`), giving the 95 % radius √(κ · c95 · λ_max).
- κ per group of the vehicle's measured vibration (`env.dn0`, the per-sample (Δa)²/2 statistic, which every flyer computes from the same sensor) and per W. Groups as G4b.
- κ is the smallest on a grid of 0.01–1000 with ≤ 5 % misses, **cross-fitted by seed parity**: fitted on the odd seeds and applied to the even, and the reverse.
- Printed per method: its miss rate on the halves it was applied to.

**Per core cell and W:** the best competitor by median L̂, and the paired HL ratio L̂(E1h)/L̂(best) with a 95 % CI.

**DECISION G3f-guaranteed: PASS** if in **every decision cell** the CI is **above 1 at both W**.

**Both decisions are reported. Neither replaces the other.**

## Pilot (pilot seeds 92101–92102; `G3f_pilot.txt`)

- The 10 flyers × light wind × mid vibration × 2 seeds: 20 flights (Octave).
- Its purpose:
  - every flyer runs on the real vibration;
  - `dn0` and `Pp` are logged for all;
  - `g3f_summary` (both parts) runs on real files;
  - the run time.
