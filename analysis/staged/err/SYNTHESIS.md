# What the paper can claim (ERR / A + C), from R0–C3 (2026-11-05)

Every number below comes from a stage whose criteria were committed before its flights. Dev numbers
are marked dev; held-out confirmations are marked confirm. No test seed or test wind day has been
used.

## 1. Claims supported

**C-neg-1: yaw modulation does not buy safe depth, during the outage or before re-entry.**

| setting | result | stages |
|---|---|---|
| sweep during the outage, steady wind (R0) | weak: 1.37 / 1.55 × | R0 |
| sweep during the outage, envelope (light wind + model uncertainty) | no scope; the sweep hurts on average (0.87–0.91) | E1 |
| sweep during the outage, R0 corner | holds only for σ_u ≤ 0.1 m/s (Dryden), steady wind, accurate drag; harmful with under-estimated drag | E1b |
| sweep under E0-kd | adds nothing (r_kd ≈ 1); the Fisher-optimal sweep is not better | E3 |
| sweep during a GNSS hover before re-entry (P2 sweep, end-on-heading, settled) | 0.93–1.00 × on dev and confirm | P2, C1 |

- Mechanism, quantified:
  - the sweep does halve the b_a error;
  - the re-entry is wind-limited (O1 1.2–1.4 ×, against O2 1.04–1.18 ×);
  - the sweep turns model error (drag, heading-dependent IMU errors) into errors at the sweep
    frequency;
  - the Fisher bound (`theory_fisher.md`) is about 3 × more optimistic than the closed loop, because
    it assumes a correct drag model.
- This is a clean, replicated negative result with a mechanism. It is publishable as the "limits of
  rotation modulation for drag-aided multirotor navigation".

**C-pos-1: a biased-high drag gain extends the safe re-entry.**
- S1-kd / S1 is 1.12–1.22 on dev. On confirm it is 1.09–1.16 in light wind (CONFIRMED) and
  1.07 [1.00] / 1.16 [1.05] in moderate (PARTIAL).
- A fixed D2 × 1.5 reproduces 60–90 % of it (C2).
- The drag-scale state never converges. It settles 1.4–1.8 × high, so this is **not** drag
  identification.
- Together with E1b's asymmetry (under-estimated drag is harmful, over-estimated is benign), this
  gives a design rule: **under GNSS denial, bias the drag model high, or release its scale.**
- Size: about 10–15 %. It is modest but robust across measured and model wind.

**C-bound-1 (A side, earlier stages; to be restated with the final platform):**
- The PCRB-based safe-depth bound (A1b), its 3D consistency (B3: 3D bound = 2D bound), and its
  insensitivity to the drag law where the filter is sensitive (B1h).
- O3 (all states true at the entry) gives 1.4–1.8 ×. That is the procedure-independent headroom
  against which every recalibration is measured.

## 2. Claims NOT supported (must not be made)

- "Yaw excitation separates bias from wind and extends the GNSS-denied range": no, in every setting
  tested.
- "E0-kd learns the drag": no. k_d is biased 40–80 % high.
- "A recalibration procedure reaches the oracle headroom": no. The hover, the sweep and the cruise
  leg all fall short. The wind headroom is in the total wind, whose mean / gust split E0 cannot
  correct separately (C3).
- Any statement about real light wind beyond the MoTUS calibration/dev days used here.

## 3. Open (stated as limitations / future work)

- A wind parameterisation with a separately observable mean at the entry. In measured light wind
  the mean-only oracle holds 1.30 of 1.44 at W 50 (C3).
- 6-DoF confirmation (E4) of C-pos-1 and of the negative result, on WFIP2 calibration/dev days.
- The frozen test run (E5) for the paper numbers, on the test seeds and test wind days.

## 4. Proposed paper structure (for the user and the advisor to decide)

1. Problem: safe GNSS-denied depth for a drag-aided multirotor in light, measured wind (A).
2. The bound and its headroom: PCRB / L* and the oracle decomposition (O1, O2, O3; mean vs gust).
3. Can the vehicle buy depth by manoeuvring? Rotation modulation during the outage (R0–E3) and
   before re-entry (C1). A replicated negative result, with the Fisher-vs-closed-loop gap explained.
4. What does buy depth: the conservative drag gain (C-pos-1), its mechanism, and the asymmetry.
5. Validation: 6-DoF and real wind (E4), frozen test (E5).
