# G3e criteria: E1g against the competitor set of 2026-11-15

Committed as final with the code before any G3e flight, after a pilot on the pilot seeds (below). The gate rule and its threshold are G3d's (`G3d_criteria.md`, from `E1_gates.md` G3), unchanged. Only the competitor set changes.

## Why G3e (user decisions, 2026-11-15; `decisions.md`)

1. **kdall is dropped.** Khaghani & Skaloud's VDM is a fixed-wing method and is not comparable to a quadrotor. It is replaced by the **quadrotor VDM of Crocoll** (dissertation KIT 2015).
2. **Two more competitors are added**, both properly sourced and read (`LIT_competitors.md`). They are the two standard families of noise-adaptive Kalman filter:
   - **IAE**: Mohamed & Schwarz 1999;
   - **VB-AKF**: Särkkä & Nummenmaa 2009.

   G3d showed that most of E1g's gain comes from its noise awareness. These two test whether that part is more than a standard adaptive filter.
3. Each competitor runs its own algorithm as its source defines it. Nothing of E1g's in-flight parts is lent to any of them.

## Competitors

| id | flyer | source | what the source does | how it is implemented |
|---|---|---|---|---|
| E0 | `e0p` | PX4 user guide (G3d) | as G3d | as G3d (**G3d file reused**) |
| A2 | `linc` | Abeywardena 2013 / Leishman 2014 (G3d) | as G3d | as G3d (**G3d file reused**) |
| **Crocoll** | `crc` | Crocoll, *Robuste Navigation für Quadrokopter*, diss. KIT 2015, ch. 6 (read) | recommended "horizontal drag model": **quadratic** drag k_fx, k_fy as **constant states** (no process noise), estimated **throughout**, no bound (internal method). Initial values from earlier flights with ±30 % (3σ). Wind static + first-order Gauss–Markov. No rotor speeds needed | E0-std's core. The drag form is forced quadratic and calibrated by the batch fit (`e1g_dragfit`, forms 'Q'), standing in for "earlier flights". From then on (t = 65 s) the drag scale is a free state with σ 0.10 (= 30 % / 3), with no bound. Wind as E0's (random walk + GM), noise at defaults |
| **IAE-R** | `iaer`, `iaert` | Mohamed & Schwarz, J. Geodesy 73 (1999) 193–203; Mohamed, diss. Calgary 1999 (UCGE 20127), §4.2, §5.2, ch. 9 (read) | innovation-based adaptive estimation, **R only**. Per measurement group, R̂ = diag(mean over the last N epochs of r rᵀ) + diag(H P⁺ Hᵀ) (eq. 4.24, residual form, diagonal case) | on E0 as in G3d (`e0p`: drag calibrated and held, defaults otherwise). Two groups: accelerometer / heading rows (every 5 ms step) and GNSS position (5 Hz). The window must hold N epochs before R̂ is used; until then the default applies (`akf_ekf_step`) |
| **IAE-Q** | `iaeq`, `iaeqt` | same; ch. 9: "it is safe to always use Q-only adaptation" | **Q only**: Q̂ = diag(mean over the last N steps of Δx Δxᵀ) (eq. 4.35, simplified form, diagonal case) | as IAE-R, with the process noise adapted instead |
| **VB-AKF** | `vb`, `vbt` | Särkkä & Nummenmaa, IEEE TAC 54 (2009) 596–600, Algorithm 1; EKF form, Särkkä & Hartikainen, arXiv 1302.0681 (2013) (read) | diagonal measurement variances inverse-gamma (α, β). Each epoch: α = ½ + ρα, β⁻ = ρβ, then a fixed-point iteration of {R = diag(β/α); KF update from the prior; β = β⁻ + (r² + diag(H P Hᵀ))/2} | on E0 as IAE, per measurement group. Prior shape α₀ = 1 as the source; scale = α₀ × E0's default variance |
| E1g | `e1g` | the user's estimator | as G3d | **G3d file reused** |
| E0+noise | `e0c` | ablation | as G3d | **G3d file reused**; reported only |

**Settings of IAE and VB-AKF (`akf_params.m`, all SOURCE).**
- The sources state their settings in epochs of their own filters: Mohamed 20 epochs at 1 Hz; Särkkä ρ = 1 − e⁻⁴ per epoch at Δt = 0.1 s, with 2 iterations.
- This filter's epochs are 5 ms (accelerometer / heading) and 0.2 s (GNSS). The sources do not say which reading carries over, so **both are flown and pre-declared**:

| reading | IAE-R | IAE-Q | VB-AKF |
|---|---|---|---|
| **count, as published** (`iaer`, `iaeq`, `vb`) | N = 20 epochs per group | N = ⌈(20/15) × n_q⌉ steps, n_q = the number of non-consider states. This is the author's rule (window slightly above the number of adapted variances), scaled as his 20 for 15 states | ρ = 1 − e⁻⁴ per epoch of each group |
| **time, the same memory in seconds** (`iaert`, `iaeqt`, `vbt`) | 20 s per group (4000 steps; 100 fixes) | 20 s (4000 steps) | ρ = (1 − e⁻⁴)^(Δt_epoch / 0.1 s) |

- For the decision, **each of the nine competitor flyers is a candidate for "best competitor"** (the one with the largest median). Taking the best of several readings favours the competitors, so it is conservative for E1g.

**Deviations from the sources (disclosed):**
- **Crocoll:**
  - k_f per body axis instead of the direction interpolation of eq. 6.58 (identical for flow along an axis);
  - E0's drag fusion instead of the Unified Model (same information, different algebra);
  - the earlier-flight prior is this flight's figure-eight calibration, so the drag states are learned from t = 65 s rather than from take-off.
- **IAE:**
  - the residual is linearised (r = innovation − H Δx), as in an EKF error-state form;
  - the GNSS group stops at the loss. The accelerometer group keeps adapting through the outage, as the method would.
- **VB-AKF:** first-order (Taylor) form of the 2013 paper (VB-AEKF).

## Reuse of the G3d flights

E0, A2, E1g and E0+noise are **not re-flown**. Their G3d files are read, which gives:
- the same seeds 92133–92182;
- the same cells (light / moderate × 0.15 / 0.85 / 2.2 m/s², `tdb2a`), path and branch;
- the same platform, MATLAB R2022b on the user's machine.

This is valid only if the G3e code leaves their flights unchanged:
- **checked here:** one flight each of `e0p`, `e1g` and `kdv` on pilot seed 92101 (Octave, 20 s branch) is **bit-identical** before and after the G3e code (`G3e_pilot.txt`);
- the new code consumes no random numbers.

The seeds are those G3d already used, and E1g's results on them are known. E1g is not changed, so nothing of it is tuned on them. The new competitors are flown on them for the first time. No new seed range is used (dev range exhausted; calibration and test seeds stay reserved).

## Flights (`g3e_cells`, `g3e_jobs`)

- 7 new flyers × 6 core cells × 50 seeds = **2100 flights** on the user's MATLAB (set `g3e`).
- Files: `results/env/g3e_<cell>_cl<flyer>_<seed>.mat`.
- The G3d files `results/env/g3d_*.mat` must be present.

## Safe distance and decision (`g3e_summary`; fixed now)

- **L*_W** as G3d:
  - W = 20 and 50 m;
  - the first error > W/2;
  - censored at the branch end;
  - a loss of control after the loss ends L* there; **a loss of control before the loss gives L* = 0 for that estimator only**, floored at 1 m in the log ratio.
- Per core cell and W:
  1. the **best competitor** is whichever of the nine competitor flyers has the largest median L*_W;
  2. compute the paired Hodges–Lehmann ratio L*_W(E1g) / L*_W(best), with a 95 % CI;
  3. **PASS** if the lower CI bound is above 1.
- **DECISION G3e: PASS** if all 6 core cells pass at both W and no file of the ten decision flyers is missing. Otherwise **FAIL**.
- **Secondary readout G3e-hv (pre-declared, reported beside the decision, not replacing it):** the same rule on the 4 core cells at 0.85 and 2.2 m/s², the vibration of real healthy vehicles (RV1–RV1c).
- Also printed:
  - all eleven medians;
  - E1g's ratio against every competitor;
  - the best member of each family;
  - the ablation ratios;
  - the losses of control.

A FAIL is reported with hypotheses only.

## Pilot (pilot seeds 92101–92104, not G3e seeds; `G3e_pilot.txt`)

- 10 flyers (the 7 new plus E0, A2, E1g) × light, moderate × 4 seeds at 0.85 m/s² = 80 flights (Octave), plus the bit-identity flights above.
- Its purpose is to see the process before the large run:
  - each new competitor flies;
  - the adapted noises stay finite and positive;
  - Crocoll's drag scale;
  - losses of control;
  - `g3e_summary` on real files;
  - the run time.
- E0's, A2's and E1g's pilot distances must equal G3d's pilot (`G3d_pilot.txt`, same seeds and platform).
