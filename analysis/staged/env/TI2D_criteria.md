# TI-2D criteria: where does TI-2's false gust floor come from?

Committed before the analysis was run. The user asked for this step on 2026-11-13 ("làm đi", option (a) after TI-2).

It is a diagnosis on the existing TI-2 flights (dev seeds 92109–92116):
- no new flight;
- no estimator or statistic is changed;
- TI-2's verdict (NOT FEASIBLE) stands.

The truth is used here only to split the error. It is never used by the statistic itself.

## Why

TI-2 failed in five cells that have no turbulence: calm at 8 m/s, steady 2 at 8 m/s, and steady 5 at 3, 5 and 8 m/s. In those cells the statistic reads 0.11–0.15 m/s where the truth is 0 (`TI2.md`).

## Hypotheses

H1–H3 are from `TI2.md`. H4 was added while reading the log code (`env_train_sample`), before any number of this analysis:
- **H1. GNSS-aided ground-velocity noise.** v_g = R̂ᵀ v̂ carries E0's velocity-estimate fluctuation, and nothing removes it.
- **H2. Drag-matrix mismatch.** M uses CB's anisotropy, and the truth differs per axis by up to ±15 %. Part of the vehicle's own air-velocity fluctuation is not cancelled.
- **H3. Coloured noise in the accelerometer path.** var(diff f)/2 removes only the white part.
- **H4. Heading / frame.** Two mechanisms:
  - v_g is rotated with E0's estimated heading, so a heading-estimate fluctuation δψ̂ times the ground speed appears as a velocity fluctuation, mostly across track (body y);
  - in steady wind, the vehicle's true yaw wobble rotates the mean wind in the body frame, also across.
  
  The log has no heading. The two mechanisms are told apart only by the calm / steady contrast.

## Split (`ti2d_summary`; the same window, flights and abstention as TI-2)

In a cell without turbulence, any g' is error. With v_t the truth air velocity (body; evaluation only) and primes meaning the line removed:
- e_g = v_g' − v_t', the **ground side**;
- e_a = v_a' − v_t', the **air side** (from the accelerometer through M and J).

Then g' = e_g − e_a, and the quantity under TI-2's square root is

  2 ŝ² = var g'_x + var g'_y − tr C_n = **G + A_m + A_c + X**

| term | definition | hypothesis |
|---|---|---|
| G | var e_g,x + var e_g,y | H1 or H4 |
| A_m | the part of e_a explained linearly by v_t' (least-squares 2 × 2 fit) | H2 |
| A_c | the rest of e_a's variance minus tr C_n, i.e. what the white-noise removal leaves | H3 |
| X | −2 Σ_i cov(e_g,i, e_a,i), the cross term | none; reported |

The identity is checked per flight: its residual must be ≤ 1e-9 relative, or the analysis is **INVALID**.

## Attribution (fixed now)

**Shares.** Each term's share is term / (2 ŝ²). Take the median of each share over all non-abstaining flights of the five FAIL cells, pooled:
- share ≥ 0.5: **DOMINANT**;
- share ≥ 0.25: **CONTRIBUTES**;
- share < 0.1: **RULED OUT**;
- otherwise: **MINOR**.

**Ground side, H1 against H4.** Two readings:
- R_y = the pooled median of var e_g,y / var e_g,x over the FAIL cells;
- R_v = the median G in calm at 8 m/s divided by the median G in calm at 3 m/s.

| condition | verdict |
|---|---|
| R_y ≥ 3 and R_v ≥ 2 | **HEADING-TYPE (H4)**: across-track and growing with speed |
| 1/3 ≤ R_y ≤ 3 and 0.5 ≤ R_v ≤ 2 | **NOISE-TYPE (H1)**: isotropic and speed-independent |
| otherwise | **MIXED / UNDETERMINED** |

Also reported per cell, for all nine no-turbulence cells:
- the median of each term;
- R_y;
- the mean ground speed;
- the steady-minus-calm difference in G at the same speed (H4's wind part).

## Limits

- 8 seeds per cell, as TI-2.
- The heading is not logged, so H4's two mechanisms are not separated directly.
- The split holds only where the truth gust is 0, so turbulent cells are not split.
- Octave run: the flights already exist only on this machine.

No fix is made here. The result and the next step go to the user.
