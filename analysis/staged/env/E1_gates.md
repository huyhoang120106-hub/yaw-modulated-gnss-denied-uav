# E1 gates: what the new estimator must show (user, 2026-11-13)

The user's instruction: set the thresholds from practice, not from the advisor ("dựa trên thực tế mà xét", 2026-11-13). Every threshold below is tied to the mission of P2: a corridor of width W = 20 or 50 m, a violation when |x_true − x̂| > W/2 while GNSS is denied, at a path speed of 5 m/s (PX4 MPC_XY_CRUISE). The outcome of a flight is its safe distance L*.

Each gate is a separate step: its own criteria file and script, committed before any run, then PASS / FAIL with numbers, then STOP. These gates are fixed now; their thresholds are not changed after any result.

E1 is a new file. E0-std stays frozen (87b4e69). The estimator never reads the truth.

## Design requirements (from TI-2D, TI-2E, TI-2V, TI-2VD)

1. Remove the vehicle's own motion with the **GNSS velocity itself** (5 Hz, noise known from the receiver), not with E0's velocity, which is fused with the vibrating accelerometer through drag.
2. Keep the gust measurement off E0's drag fusion, so the two sides cannot share the vibration noise (cross term X).
3. Do not take the drag scaling (V, m_x) from E0's air-velocity estimate alone.
4. Keep the white-noise subtraction for the accelerometer (it works: A_c ruled out).
5. Estimate the accelerometer noise level in flight and give it to the filter, instead of a fixed tuning.

## Gates

| gate | what | threshold | why this number (practice) |
|---|---|---|---|
| **G1. Gust intensity ŝ** | the measurement alone | median ŝ / s_true in [0.77, 1.30]; median \|err\| ≤ 0.1 m/s where s_true < 0.3 m/s; must hold at **vibration 0.15 and 0.85 m/s²**; 2.8 m/s² reported only | the gust classes in use (MIL-F-8785C light / moderate / severe; MoTUS light against WFIP2 moderate) are about a factor of 2 apart, so ±30 % still puts a day in the right class; 0.15–0.85 m/s² is the post-filter range of 20 real PX4 vehicles (B2a) |
| **G2. Drag scale k_d** | k̂_d at t_loss | median \|k̂_d / k_d − 1\| ≤ ε_W, and the ±2σ interval holds the truth in 90–98 % of flights | ε_W is the k_d error whose drift over the E0 safe distance uses at most a quarter of the corridor. Inferring air velocity from quadratic drag, δv/v = ½ δk/k, so drift ≈ ½ ε (v_air / V) L. With E0's median L* (P2) and the cell's v_air: about **10 % at W = 20 m** and **20 % at W = 50 m**. The exact ε_W per cell is computed in G2's criteria file from these inputs, before any E1 flight |
| **G3. Safe distance** | L* of E1 against E0, kdall, khgm on the same seeds | Hodges–Lehmann ratio of L* against the **best** of the three, 95 % CI above 1, in light and moderate wind, W = 20 and 50 m. Also reported (not a gate): the share of the oracle headroom captured, (L*_E1 − L*_E0) / (L*_O3 − L*_E0) | the claim of the paper is "flies farther without GNSS"; it must hold against the strongest existing method, not only against E0 |
| **G4. Honest prediction** | the predicted safe distance L̂ against the true L* | L̂ > L* (the vehicle believes it is safe when it is not) in ≤ 5 % of flights; and median L̂ / L* ≥ 0.7 | a 5 % miss rate is the usual 95 % confidence of a safety bound; a bound below 0.7 of the truth wastes more than a third of the usable distance |
| **G5. Robustness** | G1–G4 again under the real-world conditions | must hold with vibration 0.85 m/s², a truth drag law different from the filter's (sh08), J ±30 %, crosswind, measured winds; **no divergence** | each condition is observed in real flight or in the sources: B2a logs, the CB drag fit, frame geometry, MoTUS / WFIP2 |
| **G6. Fairness** | the comparison itself | same seeds, sensors and winds for all methods; no method reads the truth; each competitor keeps its own tuning | a reviewer check, not a number |

## Seeds, size and platform

- Development: dev seeds 92101–92200, N = 50.
- Reported numbers: N = 200. Test seeds 93201–93400 only at P6.
- Runs on the user's MATLAB R2022b. One comparison table is never mixed across platforms. The measured-wind files are not in git (`results/`); the user gets exact download and preprocessing steps.

## Order

1. G1: the measurement alone, no filter change.
2. Blocks ② (gust model from ŝ) and ③ (k_d as a state with a broad prior), then G2.
3. The full estimator, then G3, G4, G5.

## Revision 1 (2026-11-13, with the G1 criteria, before any G1 flight)

- **Sample size of G1.** G1 is a per-cell median rule over many cells (77 cells: winds × speeds × vibration levels), as TI-2. It uses 8 new dev seeds per cell (616 flights), as TI-2 and TI-2V did. N = 50 stays for the gates on the safe distance and the prediction (G2–G5).
- **Requirement 3** (drag scaling not from E0's air velocity alone) is not part of G1. It moves to blocks ② and ③, where the filter knows its own noise level (requirement 5). Thresholds are unchanged.

## Revision 2 (2026-11-13, user decision, before any E1a flight; `decisions.md`)

- **Block ③ changes:** the drag scale is not learned in flight. It comes from calibration and is held as a consider state with its uncertainty, as PX4 (EKF2_BCOEF) and E0-std do. Pilot evidence: `E1a_pilot.md`.
- **G2 is replaced:** "robust to a drag-scale calibration error" replaces "learns the drag scale". The ±15 % per-seed draw is in every flight. Its ends (`dp15`, `dm15`) and a different truth drag law (`sh08`) are robust cells of E1a. The effect on the safe distance and on its prediction is tested in G3–G5, whose thresholds are unchanged.
- E1a tests G1b (the gust reading of E1g) only.
