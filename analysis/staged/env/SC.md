# SC result: scouting E1h against IAE-R and VB-AKF (real vibration, mid / high)

- Criteria: `SC_criteria.md` (ec4b901).
- 400 flights on the user's MATLAB, dev block F (92451–92470).
- No file is missing.
- Speed faults: VB(s) 1, E1h 2, of 80 flights each.

## Reading by the fixed rule: **E1h is not behind anywhere**, so G3f is run as committed

- E1h has the largest median L* in 15 of 16 cell × W × competitor medians. The exception: moderate wind, high vibration, W 20, IAE-R(s) 93 against 89 m.
- No CI is below 1.
- **E1h is clearly ahead** (CI above 1) in light wind at W 50:
  - mid vibration: 1.33 against IAE-R;
  - high vibration: 1.31–1.55 against all four.
- Elsewhere it leads by 0–33 % with CIs that include 1 (20 seeds).
- The G3f pilot's hint (two seeds, E1h behind at W 50) was noise.

## Diagnostics (medians), for the paper and the design

- **The R the filters use at the loss is the same:** IAE-R and VB-AKF learn from their innovations the noise level E1h measures from the sensor (about 1.0 m/s² at mid, 1.4–1.6 at high vibration).
  - So **the noise-awareness part of E1h is matched by the classic adaptive filters**. Its novelty is small, as expected (LIT_competitors).
  - E1h's lead must come from its other parts: the measured gust model (σ per step 0.016–0.030 against the default 0.039; τ 6.5–12 s against 16.7 s) and the calibration.
- **E1h's velocity error at the loss is larger** (|v0| 0.37–0.62 against 0.27–0.49 m/s), yet it flies farther.
- **E1h's own position std at 60 s is smaller in light wind** (18–19 against 45–48 m). It is more confident; G4b's calibration handles that.
- **IAE-R(s)'s wind error at the loss is large** (2.7–7.3 m/s), with its velocity error normal: the bias compensation seen in OHR.
