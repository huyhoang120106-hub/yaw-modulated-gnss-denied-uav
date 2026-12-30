# Decisions log

## 2026-11-01: switch to PLAN_v3

Plan: `analysis/PLAN_v3.md` (user + advisor, written outside the repo, committed unchanged).
It replaces `PLAN.md` (2026-10-13) as the research direction.

| Item | Decision | Evidence |
|---|---|---|
| (B) conformal escape time | **Closed.** Dev: M1 / M2 efficiency <= 0.98 x M0b (rule needed 1.10 x). The test run (seeds 93201-93400) was **not** run. | `analysis/staged/stage5.md` |
| FEJ variant (M0c) | Closed: identical to E0-std at 200 Hz. | `analysis/staged/stage5.md` |
| WP-N NN control correction | Negative result, closed. | WP-N report |
| Old Stage 5b (yaw window before t_loss) | **Cancelled** by the user, replaced by P2. 6 of 150 flights had run (S0, seeds 92101-92106); their files moved to `results/superseded/` (not in git). No result was evaluated. Code from fe98ec8 stays as record, unused. | this file |
| `analysis/criterion_escape_v2.md` | Kept frozen (ece4b21) as a record; not the active criterion. | — |
| E0-std | Frozen at 87b4e69 (tag `e0-std`, local only: push from the user's machine). | `analysis/staged/stage1c.md` |

## 2026-11-01: WFIP2 replaces NREL M5 (user)

- NREL NWTC M5 is no longer available (NREL renamed NLR; the M5 archive was removed).
- Moderate/strong wind source is now **WFIP2 sonic data, Wind Data Hub, CC-BY 4.0**:
  `met.z21` (sonics 3/10/21 m, 20 Hz), alternative `met.z19` (3/10/17 m). The 21 m (or 17 m)
  sonic is used with **no height conversion**.
- `analysis/PLAN_v3.md` section 2 updated (data table and the height-conversion bullet).
  The other mentions of "NREL M5" / "NREL days" in PLAN_v3 (sections 4 P1–P6, 5, 6, 7) are
  left as written and **read as WFIP2**.
- Rule R7 in `analysis/staged/P1_rules.md`; instructions in `data/README_wind.md`.

## 2026-11-01: P1 gate passed conditionally; WFIP2 raw format corrected

- No 20 Hz WFIP2 series yet (only the 15-min b0 product). Options were put to the user;
  the user answered "tự làm đi" (do it yourself), taken as approval of the recommended option:
  - **P1 gate: conditional pass.** Light wind: MoTUS 20 Hz measured. Moderate/strong: WFIP2
    b0 calibration days give the measured 15-min mean and turbulence variance; until the 20 Hz
    files arrive, P2 may use Dryden turbulence driven by these measured statistics, as PLAN_v3
    P2 allows ("or Dryden if P1 failed"). P2 results for these classes are labelled
    "Dryden calibrated to measured statistics", not "measured wind".
  - **Condition:** the 20 Hz level-00 files of the R9 calibration days must be in hand before
    P4a (spectra for the bound) and P2's moderate/strong class is then re-run on measured wind.
    Test days are fetched only before P6.
- Raw format: the Hub metadata and example file give u, v in columns 9, 10 (12 columns, no qc);
  the converter follows the Hub (rule R9).

## 2026-11-01: user answers to PLAN_v3 section 7 and open P1 points

- Direction approved: (A) + (C) + validation on real flight logs.
- No lab flight logs; real-log validation uses public logs only.
- Wind source change NREL M5 -> WFIP2 approved.
- NN by wind class (P3): kept as planned, only if P2 shows headroom; dropped if not suitable.
- Journal: later.
- WFIP2 day rule: left to Claude; the committed day-median rule (R3/R7/R8) is kept.
- INSANE: later, when P5 needs it.
- WDH account: the user has one; the 20 Hz download is done when `WDH_USER` / `WDH_PASS`
  are set in the environment (a new session picks them up).

## 2026-11-01: P2 outcome changed to safe zone length L* (user)

- Option 1 of `analysis/staged/P2_feasibility.md`: the zone length 200–1500 m was only an
  example. Outcome per seed: **L*_cross** (straight) and **L*_return** (in and back).
  Main comparison L*(S2)/L*(S1), paired, Wilcoxon α = 0.05; secondary L*(S2)/L*(O3); main
  figure P(L* ≥ L) for S1, S2, O3. Criteria: `analysis/staged/P2_criteria.md`.
- **v_max = 23.3 m/s (airspeed)** for the speed sweep (5 m/s to v_max), computed from
  datasheet values: T-Motor MN505-S KV320 with P20*6 at 24 V and 100 % throttle, 5372 gf
  per motor ([TM], store.tmotor.com goods.php?id=698, read 2026-10-27; `config/p3_params.m`),
  m = 7.91 kg and D2_x = 0.36 (CB Table II and drag model): T_max = 210.7 N, T/W = 2.72,
  tilt 68.4°, v = sqrt(m g tan 68.4° / 0.36) = 23.3 m/s (26.5 m/s with D2_y = 0.28).
  No reserve thrust for control is kept (bound). Sweep grid v ∈ {5, 10, 15, 20} m/s.

## 2026-11-01: P2 criteria revision 1 (user review, before any P2 code)

- **Tilt limit for the speed sweep: PX4 MPC_TILTMAX_AIR default 45°** [PX4 parameter
  reference, read 2026-11-01]; the full-thrust tilt 68.4° is not used (no control margin).
  **v_max = sqrt(m g tan 45° / D2_x) = 14.7 m/s airspeed -> 14 m/s.** This **supersedes the
  23.3 m/s** entry above. D2 is CB's quadratic-only fit in N s²/m² (linear fit would give
  28.3 m/s; caveat). Sweep v ∈ {5, 10, 14} m/s, 20 dev seeds, T_cal = 40 s, only if the main
  run passes.
- **P2 PASS on T_cal = 40 s**; T_cal = 20 s secondary.
- **New TEST seed range 95001–95200** for P2 (paper numbers), with the MoTUS and WFIP2 test
  days; run only after the pipeline is locked and after the user's OK. It does not overlap
  dev 92101–92200, calibration 94001–94200 or the P6 range 93201–93400.
- L*_return: 10 m grid monotonicity check on 3 dev seeds first; non-monotone -> smallest
  violated depth on the grid.

## 2026-11-02: direction after A1b–A1e (user approved)

- **(C) yaw-sweep recalibration dropped** (P2 FAIL; P2_diagnosis, A1b).
- Paper claims: (1) the coupled wind–IMU PCRB is the limit; (2) the usual filter (E0-std)
  reaches 45–63 % of it, for reasons inside the filter; (3) a filter designed to the bound's
  model gets close to it. Secondary: speed law (A2), IMU regime map (A3).
- Order: **B1** 2D robustness to model mismatch → **B2** real PX4 logs (P5) → **B3** 3D
  (6-DoF truth of P3D Step 1) → **B4** frozen test run → B5 secondary results.
- PLAN_v3 itself stays as approved; these changes are recorded here for the advisor.

## 2026-11-02: defect found in A1d / A1e (before B1)

The A1d shadow and A1e in-loop linear filter took the drag coefficient from
`a1b_params` = **the truth D2** (`p.drag.D2`), while E0-std uses D2 × (1 + 0.15 u) drawn per
seed. The A1d criteria said the shadow uses "only E0's own knowledge": not true for the drag
coefficient. **The A1d / A1e gains (19–32 % shadow, 32–54 % in the loop) are therefore
optimistic.** B1 first repeats A1e with the linear filter given E0's drag coefficient.

## 2026-11-12: framing of the user's own estimator (user)

- **The estimator of the paper is the user's own**, not kdall. kdall (drag scale estimated over the whole flight, VDM-style: Khaghani & Skaloud 2016; Crocoll & Trommer 2014) is the main published competitor.
- **Route:** find kdall's flaws with evidence (ENV1d, ENV-E, ENV-F), then design an estimator that removes them and is at least as light (states, computation) as kdall. Kept for the paper only if, in closed loop on held-out seeds, it is at least as accurate as kdall and better on the flaw axes.
- **Fairness:** kdall's flaws that may come from our implementation (drag scale free and unbounded from take-off) are fixed in the kdall baseline as well (a fair "kdall+"), so the comparison is not against a straw man.
- **Scope: paper 1 only** — how far can it fly safely: own estimator + safe-distance predictor + safety map + return. Steering to minimise the deviation (uncertainty-aware guidance) is set aside (user, 2026-11-12): not part of this work until the user reopens it.

## 2026-11-13: TI-2 scope, no-turbulence winds left out (user)

- **Decision (user, after seeing TI-2 / TI-2D / TI-2E):** "ngoài đời làm gì có trời lặng; đã bay thì ít nhất có gió nhẹ" — leave the no-turbulence winds (calm, steady 2, steady 5: a constant wind with no gusts) out of the scope of the gust-intensity statistic. In flight there is always some turbulence.
- This was decided **after** the TI-2 result was seen. TI-2's verdict under its committed criteria stays **NOT FEASIBLE** and is not rewritten (`TI2.md`, `TI2_summary_output.txt`). The re-read under this scope is printed separately (`ti2_summary(od, drop)`, `TI2_scope_output.txt`); no threshold, rule or flight changed.
- Under this scope:
  - **FEASIBLE**: core 21 cells, PASS 18, FAIL 0, NOT MEASURABLE 1 (moderate at 3 m/s), NOT FLOWN 2.
  - Robust: the code prints "and ROBUST", but robustness holds **only for the drag law (sh08)**. The vib1 cells did not vibrate (`TI2.md`), so motor vibration is **untested**.
- Known limit carried forward: a false floor of about 0.11–0.15 m/s. It comes from E0's ground velocity (TI-2D, TI-2E: about half drag-fusion damping, half GNSS-level noise). It adds in quadrature: about +9 % at a true σ of 0.3 m/s and +2 % at 0.7 m/s.
- The lowest turbulence that was tested and passed is Dryden σ = 0.2 m/s, with a true horizontal σ of about 0.17–0.19 m/s. Below that the statistic is not validated.

## 2026-11-13: drag scale from calibration, not learned in flight (user)

- **Decision (user, "lm đi", after the E1a pilot flights, `E1a_pilot.md`):** the new estimator E1g does **not** learn the drag scale in flight. It takes it from calibration and holds it as a consider state with its uncertainty. That is what PX4 does: EKF2_BCOEF_X/Y is a parameter set from flight-log calibration, not a filter state. E0-std does the same.
- **Why:** on the pilot seed, the free drag scale drifted 50–110 % during straight, constant-heading flight, even without vibration and with the measured gust intensity, with a σ of only 0.02–0.03. kdall did the same. It also distorted E1g's air velocity and gust reading in moderate wind. The user asked that everything stay realistic, feasible on a real vehicle, and reasonable ("mọi thứ thực tế xíu … có thật trong thực tế có thể làm và hợp lý").
- **The new parts of E1g:**
  - the gust intensity, measured in the GNSS phase with the GNSS velocity and E1g's own air velocity, sets its gust model (block ②);
  - its own accelerometer white-noise estimate enters R (requirement 5).

  Both use only data a PX4 log already has.
- **Gate G2 of `E1_gates.md` is replaced (revision 2):** robustness to a calibration error of the drag scale, instead of learning it. The error is the ±15 % per-seed draw of every flight, with its ends (dp15, dm15) and a different truth drag law (sh08) as robust cells. It is tested on the gust reading here (E1a / G1b) and on the safe distance and its prediction in G3–G5.

## 2026-11-14: plan v4 — the measure → cluster map → safety map → return chain; official results in 3D (user)

- **The user's chain** (image of 2026-11-14): with GNSS, the vehicle measures its wind (gust, mean wind). After the loss:
  - a **cluster map** gives its wind class with a probability ("light gusts, 85 % sure");
  - a **safety map** gives that class's safe range ("about 150 s");
  - these decide **when to return**.

  PLAN_v3 did not contain this chain. `analysis/PLAN_v4.md` now does, and is the governing plan; `CLAUDE.md` points to it.
- **Official results come from the 3D 6-DoF simulator** (B3a plant + E1g ported onto E0-3D), as the user asked: "kết quả của 3D đưa vào mới phù hợp thực tế hơn". 2D is development only, and no 2D number is reported as a paper result. The safety map is built in 3D.
- G3 (2D, running) is kept as a development gate: it decides whether E1g is worth porting to 3D as designed.

## 2026-11-14: plan v4 choices; real data = PX4 Flight Review only (user)

- The user accepted the proposed choices ("cũng được"):
  - comparison at both levels, with the main claim on the whole chain;
  - cluster map by gust × mean wind with a measurement-based probability, checked for calibration;
  - safety map in distance at the 95 % level, built in 3D;
  - return when out + back + turn margin reaches the mixture's 95 % safe distance.

  Recorded in `PLAN_v4.md` Section 6.
- **Real flight data: PX4 Flight Review only.** The user has no vehicle to fly and cannot reach the INSANE dataset. P5 replays E1g on FMU-v5 logs with GNSS hidden from a random time; the truth is the logged GNSS, with an RTK subset.

## 2026-11-14: drag logic, calibrated vs estimated in flight (user: "khớp dữ liệu logic lại với nhau, ghi plan")

- **Calibrated once per vehicle configuration:** k_d, drag per unit mass. It is a property of the airframe. Calibration is a batch fit on data with heading or speed changes, cross-validated, and its holdout error becomes E1g's uncertainty.
- **Estimated in flight:** the mean wind and the gusts.
- One logic for 2D, 3D and real logs. `PLAN_v4.md` Section 4c records it, with five consistency checks between simulation and reality:
  1. calibration error ±15 % against the real holdout error;
  2. drag-law shape, CB quadratic against B2a linear-dominated (an open point for 3D);
  3. E1g's drag form on logs, one identifiable form;
  4. the vibration level seen by E1g on real logs;
  5. a configuration change means re-calibration.

## 2026-11-14: realistic drag law and simulated calibration (consistency checks 1–3); vibration check now (user)

- **Approved** ("oke nếu thực tế ổn và có khả năng như vậy, và là điểm 4 luôn đi"):
  - from the calibration step on, before 3D-a, the simulation truth draws a mixed drag law per seed, with its linear share from B2a's measured range;
  - E1g uses one identifiable effective drag form, calibrated by the same batch fit as on real logs, run on the simulated GNSS phase;
  - the calibration error comes from the method, not from an assumed ±15 %.

  This replaces the user decision of 2026-10-13 (CB quadratic truth) for those stages. The stages already run keep their committed setting.
- Consistency check 4 (vibration level of real Pixhawk 4 vehicles) runs now as stage RV1 (`RV1_criteria.md`).

## 2026-11-14: vibration scope = healthy vehicles (user)

- **User:** "rung kiểu là nhiễu thôi … máy bay bình thường, cánh quạt ổn, thì rung khá là ít; đừng làm cho rung nhiều kiểu máy bị hỏng cánh, bất hợp lý". Vibration is modelled as the sensor noise of a **normal, well-maintained** vehicle. Damaged vehicles (bad propellers, loose mounts) are **out of scope**: they should not fly a GNSS-denied mission. That is stated as a limit of use.
- Consequences:
  - core vibration levels stay those of normal vehicles (0.15–0.85 m/s², B2a);
  - 2.8 m/s² stays a reported-only case, never a gate;
  - RV1 keeps its committed rule. If it says REVISE, the "healthy" subset of the real logs is defined by **PX4's own logged health indicators** (accelerometer clipping, PX4 vibration metrics; thresholds sourced from the PX4 documentation in that stage's criteria, written before use), not by a threshold chosen after seeing the numbers. The simulated levels are then drawn from the healthy subset only.
- E1g's own noise estimate gives a simple in-flight health flag: above the validated level, it reports "outside the validated envelope" instead of a safe range. This is a safety feature, not a test focus.

## 2026-11-14: G3 withdrawn; RV1b (healthy vehicles), then the improved gust measurement (user)

- The user stopped G3 before any result: its vibration levels (0.15 / 0.85 m/s² per sample) are not those of real vehicles (RV1: median 2.7 m/s²).
- Order: (1) RV1b, healthy vehicles by PX4's own criteria and their noise distribution; (2) the gust measurement improved for that noise, with new criteria and seeds.

## 2026-11-14: vibration levels for the next stages (user, after RV1b)

- **User:** keep 0.15 and 0.85 m/s² as normal vehicles, add one level for a vehicle with a slight problem, and do not study damaged or badly vibrating vehicles ("đừng xét máy hỏng hay vấn đề nặng … phí thời gian").
- **Levels** (per-sample white noise at the filter rate):

  | level | vehicle |
  |---|---|
  | 0.15, 0.85 m/s² | normal |
  | **2.2 m/s²** | borderline: the upper end of the real Pixhawk 4 vehicles that pass PX4's own vibration rules (RV1b: healthy max 2.16, median 1.1) |

  Above 2.2 m/s² is **out of scope**: every such vehicle in RV1b fails PX4's raw-acceleration rule or clips. 2.8 m/s² is no longer used.
- RV1b's INSUFFICIENT stands as reported. The user chose not to extend the sample: the levels above are read from the 11 healthy vehicles.
- Added as `n.vib` entry 7 (`wpn_params`) and model `vp220` (`env_run`). Existing entries are unchanged.

## 2026-11-14: 2.2 m/s² is a core level; more logs (user)

- **User:** "đưa 2.2 vào chính đi, tại đây là máy thực tế vẫn bay ổn; nếu 2.2 mà ổn thì mức ở dưới chắc chắn tốt rồi".
  - **2.2 m/s² is a core vibration level.** It is the upper end of normal vehicles: in RV1b it passes PX4's own rules, and it matches PX4's "borderline-acceptable" S500 example.
  - Core levels are 0.15, 0.85 and 2.2 m/s², and every gate must pass at all three.
- **More logs** to make the boundary firm: stage RV1c (`RV1c_criteria.md`). If the healthy p90 of the larger sample is above 2.2, the upper core level is raised to it. It is never lowered.

## 2026-11-14: step 2 = G1c (user, "làm đi")

- (a) E1g flies the vehicle in the measurement gate (E0 passive).
- (b) Lag-1 gust statistic.
- (c) In G3's re-specification, the competitors (E0, kdall, khgm) are given the vehicle's measured accelerometer noise, as PX4 users tune EKF2_ACC_NOISE: a fair comparison, not a weakened one.
- RV1c's INSUFFICIENT (14 of 15) stands. The 2.2 m/s² core level does not depend on it. More logs will be fetched when the safety map needs the distribution.

## 2026-11-14: G1c's failing corner treated as a limit of use (user)

- G1c failed by 1 of 60 flown core cells: very weak turbulence (0.16 m/s) × 3 m/s × 2.2 m/s². It reads about 0.27 instead of 0.16 m/s (|err| 0.155 > 0.1).
- **User:** this corner is not a meaningful operating case ("bay chậm … rung cao nhất vô lý"). It is recorded as a **limit of use**: below about 0.2 m/s of turbulence, at slow flight with borderline vibration, the gust reading is about 0.1 m/s high, with no practical effect on drift. The G1c verdict stays **FAIL** as reported. No threshold or rule was changed.
- E1g's gust measurement (block ①) is accepted for the next stages with that limit. The strong-wind sh08 reading (0.72) goes to the realistic-drag step (consistency checks 1–3).

## 2026-11-14: DR result carried forward

- **DR part 2 PASS:** the gust measurement holds with the realistic drag (60 / 63, 0 FAIL).
- **DR part 1 LARGER:**
  - the calibration error is |e| median 4.8 %, p90 19 %, max 74 %, with form L in 98 % of flights;
  - the calibration step stays inside every flight from now on (cond `e1cal`), instead of a ±15 % draw;
  - its own σ is over-confident (coverage 0.56), which G4 must handle.
- **Proposed for G3** (to confirm with the user): give E0 and khgm the same calibrated drag (as PX4 users calibrate EKF2_BCOEF) and the vehicle's noise level. kdall learns its own drag scale, as published.

## 2026-11-14: G3b design (user, "làm đi")

- The competitors are set up as a PX4 user would:
  - the same drag calibration and noise awareness as E1g (E0+, khgm+);
  - kdall+ learns its drag scale from the calibrated value, as published.
- E1g differs from E0+ only in the measured gust model.
- Seeds 92133–92182 (the withdrawn G3's, never read) are reused: they are the last 50 dev seeds.

## 2026-11-14: G3b withdrawn, G3c instead (user)

- **User:** the competitors must not borrow E1g's parts ("sao lại cho mượn … bộ của nó không có sao lại thêm vào").
- **G3c:** E1g, complete, against E0, kdall and khgm exactly as they are (PX4 as shipped; as published). G3b was withdrawn before any result.
- The per-part analysis (which of E1g's parts gives the gain) is left for later, if a reviewer asks.

## 2026-11-14: G3c final (user, "t nghĩ ổn")

- **E0 as the PX4 manual says:** drag calibrated from a log; noise and gust parameters at defaults.
- **A loss of control before the loss gives L* = 0 for that estimator only.**
- **One ablation flyer, E0+noise** (E0 + E1g's noise awareness, no gust measurement), reported only. Through E0 → E0+noise → E1g it separates the gain of the two new parts in the same run ("cho mượn để test", without changing the decision).

## 2026-11-14: competitor principle; G3c withdrawn, G3d (user)

- **User:** each competitor runs its own algorithm as its paper or manual does; ours runs ours; all are compared on the same new flights. In 3D, kdall becomes the full VDM of its paper. Each large run is preceded by a pilot of moderate size.
- **Competitors:**
  - E0 as the PX4 manual (drag calibrated from a log; defaults otherwise);
  - A2 as Abeywardena 2013 / Leishman 2014 (linear drag calibrated offline, no wind);
  - kdall as Khaghani & Skaloud 2018 (constant parameter states from the identified prior, 10 % 1σ, free, no bound).
- **khgm** is our own earlier candidate, so it is not a competitor.
- **E0+noise** stays as a reported ablation.

## 2026-11-15: competitor set for G3e (user)

- **kdall dropped** (user: Khaghani & Skaloud's VDM is fixed-wing, not comparable to a quadrotor). It is **replaced by the quadrotor VDM of Crocoll** (diss. KIT 2015, horizontal drag model; user: "là bây giờ bỏ kdall … thay bằng vdm crocoll").
- **Two more published competitors, read and approved** (user: "làm đi, chuẩn chỉnh"):
  - **IAE**: Mohamed & Schwarz 1999 / Mohamed's dissertation;
  - **VB-AKF**: Särkkä & Nummenmaa 2009.

  Each runs on E0 as its source defines it, with nothing of E1g's.
- **G3e** (`staged/env/G3e_criteria.md`):
  - G3d's flights and decision rule, with the new competitor set;
  - E0, A2, E1g and E0+noise are read from the G3d files, and only the new flyers are flown.

## 2026-11-15: optimise E1g before comparing (user)

- **User:** E1g is not yet optimal; optimise it fully first, then compare. The G3e large run is postponed; its competitor code stays.
- **Scope now:** O1–O3, the wind part:
  - O1: diagnose the low-vibration loss;
  - O2: measure the slow wind drift;
  - O3: measure the gust time constant.

  The drag calibration (O4) comes later.
- **Seeds** (user: "tải thêm nhiều seed nữa, bao h đủ thì thôi"):
  - the dev range is extended from 92201 on, in blocks of 50, up to 93200 (93201+ stay test, 94001+ calibration);
  - each block's purpose is written before use;
  - the block for the final comparison is never used for tuning.

## 2026-11-16: O2 result: E1h accepted (by the fixed rule)

- E1h (gust σ and τ from the structure function of the non-detrended wind series) replaces E1g. O2 ACCEPT: +14–40 % at 0.15, not worse anywhere, 0 losses of control (`staged/env/O2.md`).
- Block A (92201–92250) is used. The final competitor comparison takes a fresh block.

## 2026-11-16: scope after O2 (user)

- **The yaw excitation part is dropped.** It is no longer relevant to the method.
- **Order:**
  1. optimise the user's estimator completely;
  2. then the competitor comparison (G3e);
  3. then 3D.

  The competitors are strong (VB-AKF and IAE recover the vibration noise), so the comparison waits until E1h is final.
- **Lowest vibration (0.15 m/s²):** real but rare. 2 of 14 healthy vehicles are near it (RV1c: 0.01, 0.18; median 1.17). A tie or a small win there is acceptable.
- **O4 is to be fixed at the root, realistically.**
  - The PX4 forwards / backwards manoeuvre is withdrawn. PX4's manual does it once per vehicle ("Fly once"), not in every mission, so adding it to each flight was not realistic.
  - O4 instead keeps the flight unchanged, models the wind as time-varying in the calibration (filter-error method) and takes the uncertainty from the likelihood.

## 2026-11-16: O4 withdrawn; next an oracle headroom stage, and the whiteness check (user)

- The O4 pilot showed the filter-error calibration biased low. The tail is an information limit of the mission data.
- The user rejected a separate tuning flight as impractical: a flight, a return, then the tuning.
- E1h's calibration stays; the honesty of its uncertainty goes to G4.
- **Next:**
  - (1) an oracle headroom stage: E1h with the truth drag, the truth wind at the loss, or the truth noise level, given for measurement only, to find where gain is left;
  - (2) a check on the real logs already held (RV1b / RV1c healthy vehicles) of whether the vibration is white (rule: lag-1 autocorrelation ≤ 0.1 keeps the (Δacc)²/2 estimate; otherwise a multi-scale, Allan-type estimate and a coloured-vibration simulation).
- Block B is unused and stays free.

## 2026-11-16: RV2 COLOURED (by the fixed rule)

- Real post-filter vibration is coloured: mostly high-frequency (aliased motor vibration). Its long-run variance at the 0.2 s block is a median 0.25× E1h's (Δa)²/2 (range 0.02–2.26).
- The simulator's white vibration is harsher than real, and E1h's estimate measures the wrong quantity. The root fix (V1 realistic coloured vibration in the simulator, V2 the long-run noise estimate in E1h) goes to the user.
- The OH large run waits: headroom measured under an unrealistic noise would be wasted.

## 2026-11-17: V3 result: REJECT (E1h stays), by the fixed rule

- E1k (block-rate fusion) is +17–40 % at the low vibration and equal at the mid level, but 6–9 % below E1h in light wind at the high vibration (CI below 1). E1h stays.
- Under the real vibration, E1h is ×5–11 over E0 at the mid / high levels.
- Per-sample fusion with the right noise level (E1j) is far worse (×0.22–0.67).
- Block C is used.

## 2026-11-17: OHR result: little headroom at the typical vibration

- Drag oracle and state oracle are both SMALL / UNCERTAIN (1 of 6 cells each).
- At the mid / high vibration E1h is near its ceiling: a perfect drag gives +1–7 %; a perfect state at the loss gives about +3–26 %.
- The headroom left is at the low vibration (about 1.6–1.8×), which is rare.
- E1h's wind error at the loss (0.75–1.5 m/s) is compensated by the bias on the straight leg; this matters for the return manoeuvre.
- Block D is used.

## 2026-11-17: G4 FAIL (by the fixed rule)

- With one covariance scale per W (fitted on V3, judged on OHR) the misses are ≤ 5 % pooled, but the prediction is too cautious: median L̂/L* 0.39 / 0.34 against ≥ 0.7.
- By vibration: over-confident at low vibration (16–18 % misses), very cautious at mid / high (0.28–0.36).
- Next step to the user: (a) group-conditional calibration on the vehicle's own measured vibration, or (b) fixing the covariance at its root.

## 2026-11-17: G4b chosen (user)

- Calibrate E1h's prediction per group of its own measured vibration (option a).
- The covariance model is not fixed at the root (user: "thôi ko phải làm tận gốc vấn đề").

## 2026-11-17: G4b FAIL (by the fixed rule)

- Misses are balanced (≤ 5 % pooled, 2–6 % per group), but the median L̂/L* is 0.37–0.44 against 0.7.
- The diagnosis `g4_spread` (P1: unpredictable flight-to-flight spread) is proposed. The threshold stays.

## 2026-11-17: after G4b; on to G3e (user)

- **G4 stays FAIL as written.** The user agreed to go on to the comparison with the honest safe distance as an added measure.
- The "no lie" part (misses ≤ 5 %) is kept. The median ≥ 0.7 is shown unreachable at a 5 % miss rate (`g4_spread`: the best ratio 0.18–0.50 in all cells). It is replaced, for the comparison, by the guaranteed safe distance L̂ at ≤ 5 % misses, each method calibrated the same way.
- This is a change of the gate's definition **after its result**, recorded here and to be stated in the paper.
- **User on novelty:** what matters is that the combination is complete, done by no one before, and better than every competitor. A web check of the combination found no prior work combining the three parts (`LIT_competitors.md`, snippet level, to be read before citing).

## 2026-11-17: SC result: E1h not behind IAE-R / VB-AKF; G3f as committed

- E1h is ahead or level in every scouted cell: clearly ahead in light wind at W 50, never behind.
- The adaptive filters learn the same R as E1h's noise awareness, so E1h's lead comes from its gust model and calibration.
- G3f (block E) runs as committed.

## 2026-11-17: G3f FAIL, both decisions (by the fixed rules)

- E1h is clearly best in light wind at the mid / high vibration: +26–46 % safe distance, +28–78 % guaranteed.
- It ties IAE-R / VB-AKF in moderate wind, and is behind them at the low vibration (−13 to −20 %; significant in moderate wind).
- E0, A2, Crocoll and IAE-Q collapse under the real vibration.
- The next step goes to the user. Block E is used.

## 2026-11-17: CS FAIL (by the fixed rule)

- The cluster map recognises the condition (73 % accuracy against 14 %).
- The class-quantile safety map is honest at W 20 but 5.3 % at W 50, and buys only +10–18 % over one fixed distance. The class oracle is no better, so the 95 % tail is set by the unknowable wind after the loss.
- Next step to the user: (a) class + own covariance per flight, or (b) on to the return rule.

## 2026-11-17: CS2 PASS (by the fixed rule); self-check mismatches explained

- The cluster-map class plus E1h's own covariance per flight (split-conformal corrected) is honest at both W (miss 2.2 / 3.6 %). It buys +11 / +24 % over the CS map and +15 / +34 % over one fixed distance.
- The code self-check showed 14 / 4536 mismatches. The cause was found on pilot data: `env.d` is the straight-line distance and can decrease.
- A re-run confirmed it: all 14 are on 7 training flights whose distance goes back, and the numbers are identical. Details in `CS2.md`.

## 2026-11-17: CE (diagnosis)

- There is room above the best competitor in every cell (ceiling / best 1.28–1.83).
- E1h is at or near its ceiling at mid and high vibration, which is why it wins there.
- At low vibration it is far below its ceiling (1.8–2.4): mainly the state at the loss (×1.44–1.83), then the drag (×1.14–1.30).
- Hypothesis: E1h's R lacks the model error, which dominates when the vibration is small. Next: an R check on G3f's files (no flight).

## 2026-11-17: AB (diagnosis)

- Without its gust measurement, E1h equals the best competitor in every cell (0.91–1.03). The noise awareness matches IAE-R / VB's learned R and is essential (×0.11–0.19 without it).
- The gust measurement is all of E1h's lead at mid and high vibration (10–31 %).
- At low vibration it does not help and points to hurting (+9–24 % without it, CIs touching 1). This is the root of the low-vibration deficit.
- Next: `ab_diag` (no flight) to find why.

## 2026-11-18: RH / RD development (G3f seeds; no decision)

- E1hr (rehearsals choose the gust model): the low-vibration deficit repaired to a tie.
- E1hd (E1hr + the rehearsal drift curve removed after the loss, predictive factor):
  - wins against the best competitor in 4 of 6 cells at both W, including light wind at low vibration;
  - ahead but not significant in moderate wind at low and mid vibration (1.03–1.11);
  - below nowhere.
- The correction was right after the loss in most corrected flights (shorter in about 10–30 %).
- The decision (block G) waits for the user.

## 2026-11-18: RE (development)

- E1he (more rehearsal data) is level with E1hd everywhere (0.96–1.02) and adds nothing in moderate wind.
- By RE's fixed rule, the block-G decision flyer stays E1hd.

## 2026-11-19: CE2 (E1hd's ceiling; diagnosis)

- In light wind E1hd is at or near its ceiling.
- The drag is no longer a limit (the drift correction absorbed it), except light wind at low vibration (8–13 %).
- What is left is the state at the loss in moderate wind (×1.13–1.36).
- Next: split it (true gust model / wind only / bias and tilt only) to see what an estimator can reach.

## 2026-11-19: CE3 (diagnosis)

- In moderate wind the gust model is not the problem (true gust model / drag oracle 1.00–1.03). Perfect models would add 0–10 % to E1hd.
- The rest of the gap is the state at the loss, which a passive estimator cannot separate on a straight leg.
- E1hd is at its practical ceiling. Next: the block-G decision run with E1hd.

## 2026-11-19: RD decision (new seeds, block G): FAIL by the fixed rule

- E1hd is above the best competitor in 2 of 6 cells at W 20 and 5 of 6 at W 50, and not below anywhere.
- Moderate wind at mid vibration is level (1.04 / 1.06).
- Hypotheses only (`RD_decision.md`). The next step goes to the user.

## 2026-11-22: MR (lose GNSS, return, re-learn, re-enter; development)

- Return: nose held is as good as or better than nose turned for every flyer. Turning hurts IAE-R(s) most.
- Re-learning settles in 68–105 s for every adaptive flyer. E0 hits the 180 s cap at mid and high vibration.
- The second pass is about as long as the first (L*₂ / L*₁ ≈ 1): the return restores safety, not range.
- Second pass: E1hd has the largest median everywhere and is above the best competitor in 6 of 12 (cell, W), below nowhere. Moderate wind at mid vibration is level. E1hd / E0 ×1.6–7.4.
- Next (waits for the user): nose held; the return rule and safety map for the second pass; then a decision on fresh seeds.

## 2026-11-24: the advisor's principle (review of PR #15, user: "theo hướng của comment đi")

- **Before GNSS is lost the UAV flies its mission normally.** Every special information-gathering or calibration activity happens only after the loss, once the UAV is back in the GNSS zone.
- **The only criterion is L\* of the final pass** into the denied zone, over many wind conditions. The return is not judged: one fixed return for every flyer (nose held); no "safe return" metric.
- Consequences (`staged/env/NM_criteria.md`):
  - no figure-eight before the loss; every flyer's drag calibration moves to a figure-eight after the return;
  - E1hd's rehearsals run only after the return; a closed-loop variant E1hdc is added (the review: an open-loop clone does not drift as the closed-loop flight);
  - the ablation E1h / E1hd / E1hdc on the final pass answers the review's question.
- **Supersedes** the 2026-10-13 rule "quỹ đạo trước t_loss phải có cơ động".
- Every earlier result (DR … RD, CE, MR) was obtained with the pre-loss figure-eight and rehearsals; it stays as reference only. M8 is not flown.
- **Drag fit (user's choice, same day):** the calibration fits and chooses its form with the filter's own wind per fix, not a free constant wind (every flyer; `NM_criteria.md`, revision 4). The free wind gave degenerate fits with the heading held (`NM_pilot.txt`).

## 2026-11-25: NM step 1 (the advisor's mission; final pass only; development)

- Rehearsals after the return lengthen the final pass by 12–25 % (E1hd / E1h, CI above 1 in 7 of 12, below nowhere; clearest in moderate wind).
- Closed-loop rehearsals (E1hdc) add nothing over open-loop (0.92–1.02, all CIs contain 1).
- By the fixed rule step 2 flies E1hd. Before it: why 16–22 % of light-wind flights do not reach the final pass (same for all three flyers).
- **Re-read after the return revision (all flights):** E1hd / E1h above in 7 of 12, below nowhere (+15–26 %); E1hdc / E1hd level. The variant rule is ambiguous (pair count: E1hd; median of medians: E1hdc by 0.5 m); the choice goes to the user.

## 2026-11-27: NM step 2 (E1 against the competitors on the final pass; development)

- E1hd / best competitor: above in 4 of 12 (+17–36 %, mid and high vibration, mostly W 50), level in 7, below nowhere. Level at low vibration in both winds and at W 20 in moderate wind.
- Without the rehearsals E1h is below the best at low vibration (0.77–0.91 in 5 points): the rehearsals bring parity there.
- E1hd / E0 (PX4): ×1.17–4.0 everywhere.
- Next (to the user): the final pass's ceiling on the level cells; then the low-vibration weakness if there is room; then the safety map.

## 2026-11-28: OC (diagnosis: do the filters know their own error once GNSS is gone?)

- The advisor (2026-11-28): E1hd reads as borrowed blocks; go deep into one algorithm. The user agreed to test the root claim first.
- OC PASS by the fixed rule (`OC.md`): E1h, IAE-R, IAE-R(s), VB and VB(s) are consistent while GNSS is there (ρ_G ≈ 0.9–1.2). Over 60 s of outage they are 2–20× overconfident, worst in moderate wind.
- E1hd and E1hdc are close to honest after the loss (their rehearsal-learned drift sets P).
- Not shown: that an honest long-horizon covariance moves the mean error. Next (to the user): a literature check, and a room check on the process noise of E1h's drag and wind states.

## 2026-11-28: WD (many real wind datasets; the advisor's instruction), choices delegated by the user

- **Sources:** WFIP2 (z18, z21, z23; 10 and 21 m) + ASIT (offshore) + MoTUS. Moderate and strong wind become measured series; today they are synthetic Dryden.
- **Size:** 600 test segments (200 per wind class), 8 flyers, about 4800 flights in one frozen run. The vibration level is rotated within a class.
- **Ours (the user, 2026-11-28: not an assembly of blocks):** one mechanism, the EKF plus process noise learned from the rehearsed outages. It replaces E1h's noise estimate, the gust measurement and choice, and the drift correction, whatever the RC result. E1h and E1hd are ablations.
- **Metrics:** primary, the advisor's L* (W = 20, 50 m); secondary, the self-decided L*, both fixed before the run.
- **Order:** RC → freeze → criteria → test segments → mechanics pilot on dev → the one run.

- **Correction (the user, 2026-11-28: "còn lên 3D nữa"):** the frozen run is in **3D 6-DoF**, as PLAN_v4 requires; 2D only for development. Order: RC → one-mechanism flyer in 2D dev → port to 3D (flyer, competitors, NM mission, measured 3D wind) → 3D pilot → freeze → the one 3D run. The segments keep the vertical wind.

## 2026-11-29: RC ROOM (by the fixed rule)

- E1h with the mean-wind random walk ×10 (q = 0.1 m/s/√s) beats E1h on half B in 11 of 12 points (median 1.21).
  - Against the best competitor: above in 8 of 12 (CI above 1), level in 3, borderline in 1. E1hd was above in 4 of 12.
  - The velocity channel gives no room (×10: 0.92).
- Consistency improves; ×10 is still too small in moderate wind (ρ(60) 2–5), so one constant does not fit every wind: the case for E2.
- **S3:** e1hqw10 is added as a reference flyer (the best fixed value), before any S3 flight; 9 flyers, 1350 flights.

## 2026-11-29: helper agents (literature, 3D scout, WS extras); reviewed

- **Literature (`LIT_E2.md`):**
  - Goodall's 2009 thesis already tunes process noise online from simulated outages with a consistency cost (land vehicle, no wind). E2 must not be sold as that.
  - E2's own part is the in-flight identification of the wind process from its own estimates.
  - The safety-map combination was not found.
  - ArduPilot's dead-reckoning failsafe (fixed timeout) is the obvious baseline for the safety layer.
- **3D scout (`S5_port_plan_draft.md`):** 11–14 working days. The S3-size run takes about 35–90 h of MATLAB; the official run may take 140–360 h, so its size is the main risk. Some cited line numbers were wrong.
- **WS extras (`WS_extra.md`, logged):**
  - AR / ARIMA forecasting is worse than E2's two-slot law in mean (+4 to +11 %) and in honesty.
  - The single-scale model is honest on Dryden twins but 2× (120 s) to 4× (300 s) overconfident on the same segments' real wind: a C4 finding.

## 2026-11-29: WSC (logged): E2's law fitted through the estimator's response

- Robust: MET. ρ(120) is 1.00–1.17 in every class and estimate case; the direct fit reaches 1.32 with a slow estimate.
- Not worse in the mean: NOT MET narrowly (strong wind, noiseless estimate: +2.2 % against the 2 % allowed).
- The correction makes E2's uncertainty independent of how its estimator responds. It does not improve the mean prediction.
- Next algorithmic step, after S3: derive the response from the EKF's own gains and fit through it.

## 2026-11-30: the scope and the criteria (the user, with the advisor's message)

The advisor's message (screenshot, verbatim): "scope đơn giản là: khu vực k có gì; UAV của tôi k có camera; gió là ngẫu nhiên; tôi cần đi thẳng; => tôi nghiên cứu xem các thuật toán khác trụ được bao lâu thì mất GPS; tôi đề xuất thuật toán của tôi sẽ cố gắng bám tốt nhất có thể".
The user: "bay xa hơn, và an toàn hơn, ít nguy hiểm hơn tiêu chí đây, có vậy thôi".

- **The criteria of the work are two: farther, and safer (less danger).** ρ (NEES) is a tool, not a headline.
- First measurement: stage SD (`staged/env/SD_criteria.md`), every flyer stopping by its own 95 % bound on the final pass, from S3's files.

## 2026-11-30: one option for after S3b and SD, NOT chosen (the user: "khá ổn … đợi kqua rồi tính"; then: "t chỉ bảo thế thôi", the direction is decided only after the results are analysed)

- **E2 + the uncertainty of its own q:** the law is learned with the uncertainty of q itself (the fit's own sampling error over the 900 s window), and the filter flies on a safe level of q, not the point estimate. Honesty by construction, still one mechanism.
- Motivation: the position error from the mean wind grows as q²τ³/3, so ρ is roughly (q_true/q̂)² when it dominates; S3's ρ(60) 1.60 / 2.71 would match q learned about 1.26× / 1.6× too small (a hypothesis).
- **Not started, not chosen.** After S3b and SD the results are analysed first; the direction (this option or another) is chosen then.

## 2026-11-30: the speed after the loss is free (the user)

- The user: "tốc độ bay đâu cần cố định, mình bay xa hơn mà an toàn hơn thế là được".
- The flight speed after the loss is a decision variable, not fixed at 5 m/s. Only the two criteria count: farther, safer.
- Fairness: competitors get their best fixed speed in any comparison. Our claim must come from choosing the speed per flight from the learned wind law, and from the stop.
- An Octave pilot (E2 v2, VB(s); 5 vs 10 m/s; 3 segments) is running to see whether the lever is real before any criteria.

## 2026-11-30: comparison with autopilot timeouts dropped (user)

- User: "mấy cái adruipilot kiểu này vớ vẩn theo cacshc a bỏ". The PX4 / ArduPilot fixed-timeout baselines
  (`SD_criteria.md`) are not part of the contribution; option A (claim against the autopilots' practice) is dropped.
- The goal stays a decisive win in farther + safer against the research competitors (IAE-R, VB and their (s) forms).

## 2026-11-30: competitor sources (user)

- VB: the authors' preprint of Särkkä & Nummenmaa 2009 is accepted as the source ("cái bài vb file pdf là ổn rồi").
- IAE-R: the J. Geodesy 1999 version could not be downloaded; no open copy is listed (OpenAlex, Semantic Scholar).
  The implementation follows Mohamed's dissertation (UCGE 20127). Pending the user's choice of how to cite it.

## 2026-11-30: AI in the safety-distance prediction; Python for the learning part (user)

- Strategy A (user): the navigation filter stays the core; AI predicts the safe distance (and time). Not "AI-based
  navigation" as a label: it must beat the S4 map and the filter's own bound, generalise to unseen segments, be
  calibrated and not over-optimistic; train / test split by flight / wind segment, never by time sample.
- Tool (user asked, recommended Python): MATLAB exports per-flight features and L* to CSV; the learning runs in
  Python (scikit-learn 1.5.2, xgboost 2.1.3, lightgbm 4.5.0, pandas 2.2.3, versions pinned). Scripts and outputs
  in the repo, seeds fixed. The simulation and the filters stay in MATLAB (CLAUDE.md rule 1 unchanged).
- Unsupervised clustering alone is not expected to give a decisive gain: CS / CS2 (2026-11-17) measured it.

## 2026-11-30: heading wiggle only when needed, never at random (user)

- User, first: "nhưng ko đc lúc nào cũng lắc thì vứt đi"; then corrected: "ko kiểu phải bỏ, mà là lúc nào lắc mới
  lắc và ko lắc linh tinh". Not dropped: a short heading change on the run-up (GNSS still there) only when the
  filter itself shows the accelerometer bias and the wind becoming confused (event-triggered, from its own
  covariance), never continuously.
- Candidate after E2 v4; its trigger and cost (how often, how long) get their own criteria before any flight.

## 2026-12-01: heading changes during the calibration figure-eight (user)

- Chosen by the user (AskUserQuestion): "Quay mũi khi hiệu chuẩn". During the figure-eight loops after the return
  (GNSS available), the vehicle changes its heading (and may vary its speed); never during normal flight.
- Why (DC.md): with the heading held, the accelerometer bias and the wind are confounded and the calibration has to
  borrow the filter's own wind (circular); the calibrated drag is about 0.5x the truth at 5 m/s. O-drag shows
  1.44-1.58x in strong wind at W 100-200 if the drag is right.

## 2026-12-01: the paper's direction is long range ("bay xa") (user)

- User: "thế là ổn mà, chốt hướng bay xa luôn đi". The headline is how far each filter goes after the GNSS loss
  before it leaves a wide corridor, and how safely it stops: the advisor's question ("trụ được bao lâu") on long
  straight flights.
- **Primary (fixed now, for S7 / S8):** W = 100 and 200 m. L\*, the fair-stop safe distance (LH's cal / fixed, danger
  <= 5 %) and the own-bound stop (as shipped), each against EVERY competitor (smallest ratio, paired, CI).
  **Secondary, always reported, never dropped:** W = 20 and 50 m. On dev E2 v2 loses there with the fair stop
  (0.83 / 0.86); the paper states it.
- Chosen after the dev results (LH, YD) were seen; the test seeds and test segments have not been touched, so the
  primary is pre-registered for S8 from here.
- Open before the freeze: KS (the claimed drag uncertainty, KS_criteria.md) and the fairness run (every competitor on
  the YC mission: E2 v2 alone gains 1.10-1.24 from the mission, e2oy in YD, so the competitors may too).

## 2026-12-01: blocks and AI are welcome if they fit together and each one earns its place (user)

- User: "thêm khối cũng chả sao lắm, qtrọng nó hài hòa thì lket với nhau mạnh hơn bọn nó là được, và phần AI kiểu nếu
  nó là 1 phần ko thể thiếu trong thuật toán mà còn cải thiện nx thì vip quá; compare thì cno ko có AI mà cái của t có
  mà mạnh thì oke". This relaxes PLAN_v5's "one mechanism, no assembled blocks".
- Conditions kept (for review):
  - every block has an ablation (ours with and without it, paired, CI);
  - an AI block is trained only on data the drone or the designer could have (no truth at run time), split by
    segment / day, never on test;
  - the competitors get the same data where it applies (their noise settings tuned on the same training set), so
    the comparison is method against method, not data against no data.
- First AI candidate (after KS, which produces its training data): a learned per-flight setting of the claimed drag
  uncertainty, from what the drone knows after its calibration. Second: a learned prior for the wind law (sigma, T,
  q) from many measured wind days. Each gets its criteria before any run.

## 2026-12-01: what is ours is not given to the competitors (user)

- User: "cái gì là của mình thì đừng cho thuật toán đối thủ tại nó có đâu mà mình có". The headline compares OUR
  SYSTEM (YC calibration mission + whole-series calibration + E2 + the drag-uncertainty claim) with the competitors
  AS PUBLISHED (their own calibration as their sources / PX4 describe it). The fairness run planned in the long-range
  entry above (every competitor on the YC mission) is dropped from the critical path.
- Kept for review: the share of each of our parts is shown by ablation ON OUR SIDE, which needs no competitor run:
  E2 v2 (old mission, old calibration) -> e2oy (new mission, old calibration) -> e2c (new calibration, own claim) ->
  e2cf / KS (claimed uncertainty). The paper never states "the filter alone is X % better" without that ablation.
- Optional, supplementary only (not run unless the user asks or a reviewer does): one competitor (VB(s)) with our
  calibration, to show that C2's calibration fix helps other filters too.

## 2026-12-02: the drag-measurement noise of the shared base is fixed for every flyer (user)

- User (AskUserQuestion): "Sửa nền cho tất cả (Recommended)".
- The base filter's accelerometer model error, the unsourced white 0.05 m/s² per 200 Hz sample, becomes PX4's `EKF2_DRAG_NOISE` default 2.5 (m/s²)² (sd 1.58 m/s²). It is a RANGE parameter with 0.5 m/s² as the sensitivity case.
- Why (`KS_debug.md`): in the reduced model with measured wind it made the bias up to about 600× over-confident. The PX4 value restores consistency. Stage 1c had left this residual unidentified.
- Every flyer, ours and the competitors, uses it. E0-PX4 becomes closer to PX4. E0-std's tag `e0-std` is superseded by stage RN for this one value.
- Every judged result before RN (up to KS / BR) came from the old base and is re-flown before use.

## 2026-12-02 — One chain: gather information → identify → carry the uncertainty → decide (user)

- User: "nếu nó tốt thì nên dùng hài hòa vào bài sẽ mạnh lên"; and "khong dùng nó để tốt thôi chứ mình cũng có đóng góp mà".
- **Main contributions stay the user's:** E2 (the wind law identified in flight from the filter's own wind estimate) and the online safety map with the stop / return point.
- **Supporting blocks**, each kept only if its ablation shows a clear gain on the same data and seeds:
  1. the calibration figure-eight sized by the flyer itself (method 2; a Fisher-information rule if it is simpler and better);
  2. the joint drag–wind identification with its joint uncertainty (drag scale, wind, offset);
  3. that joint uncertainty carried into the GNSS-denied filter (not zeroed at the calibration), so the bound stays honest on the straight leg and after a turn back.
- **Novelty:** Fisher-information excitation design is established practice. It is cited as a tool serving E2 and the safety map, never claimed as new. Literature check before writing.
- **Ablation table** (planned):
  - fixed 20 m loop vs self-sized;
  - P_k only vs the joint covariance;
  - a set wind law vs E2;
  - a fixed stop / PX4 rule vs the safety map.

## 2026-12-03 — set values allowed when realistic (user)

- The user: "ko cần cố định tự ước lượng toàn bài đâu, tùy theo nó hợp lý và thực tế hay ko thôi". Not every value
  must be estimated in flight; a set value is allowed when it is realistic (sourced, or tuned on calibration data
  only, as PX4's EKF2_DRAG_NOISE), never tuned on test data or chosen because it wins.
- Consequence for the drag-scale claim: 1 % is not realistic here (the drone's own calibration errs by up to 9 %,
  RQ / `RQ_criteria.md`); a realistic set value (8 %, Schmidt, truth drag) halved L\*200 (403 vs 752 m, NEES60 5.57,
  `KM_criteria.md` K1). H-corr (contribution item 3 above) stays the next test.

## 2026-12-04 — the competitors also fly the wide figure-eight (user)

- User: "thì m cho cách thuật toán kia chạy rộng ra là đc" (after the comparison audit: ours flew the 60 m loop, the
  competitors only the 10 m one).
- Narrows 2026-12-01 ("what is ours is not given to the competitors"): the loop width is mission geometry, given to
  every flyer. Then the user: "sao ko cho nó quay đầu": the heading changes too, so the competitors fly our whole path.
  Still ours only: the all-loop smoothing calibration, E2's law, the KM claim.
- RN revision 5 / 5b (`RN_criteria.md`): set `rnw` (the five competitors and E2 v2 on our path); OURS must beat all ten
  competitor flights (each keeps its better mission); METHOD60 and WIDE logged.

## 2026-12-04 — the comparison's remaining limits: all four fixed (user)

- User (AskUserQuestion): "Cả 4 (Recommended)".
- (1) The noise-adaptive competitors are tuned as ours was: memory x 0.5 / x 2 on our path, each keeps its best (RN
  revision 7). (2) OURS frozen to e2cm before any RN result. (3) The model-form case (truth = CB's linear fit) is a
  required S7 sensitivity case, every flyer. (4) The 3D port (S5) starts now, in parallel with RN.

## 2026-12-04 — the six 3D port decisions (user, S5_port_plan_draft.md Section 2)

1. Segment time base: 1:1, as 2D.
2. Vertical wind of the MoTUS segments (w = 0 there): Dryden vertical, sigma_w = sigma_u x the MIL ratio, as B3b;
   all 150 segments kept, the synthetic vertical stated.
3. z vibration: re-extracted from the 12 public Flight Review logs (`experiments/rv1/rv2_library.py`,
   `data/README_vib.md`); if the network blocks it, exact instructions for the user.
4. ~~E2's law stays horizontal~~ REVISED the same day (user: "1 bài nghiên cứu xịn phải đầy đủ chứ"): E2 learns a
   horizontal AND a vertical law (own sigma, T, q per direction). Its vertical part has its own ablation (e2cm vs the
   horizontal-only E2, everything else equal; horizontal L\* and the vertical NEES reported whatever they give).
   Claims about the vertical law use only the segments with measured w (ASIT, WFIP2: 117); the 33 MoTUS segments fly
   a synthetic Dryden vertical (sigma_u x the MIL ratio) and are excluded from that ablation's claim. The
   competitors stay as their sources define them. Cost: one more 3D flyer (about +10 % of S7 / S8).
5. IAE / VB: the barometer is its own adapted group.
6. e0p in 3D: a FULL PX4 EKF2-class baseline (not E0-3D + calibration). Consequence: 3D e0p differs from 2D e0p,
   so RN's e0p result does not carry over; it is re-judged in 3D only. Its states, fusions and defaults are read
   from the PX4 source / documentation of one named release before coding, each value tagged SOURCE.

## 2026-12-04 — every RN flyer flies 4 calibration loops (user: "theo m nên giữ cố định hay giữ luật tự dừng"; I recommended fixed)

- The settling rule let each flyer decide 2-4 loops from its own wind estimate, so flyers met different wind on the
  same segment, and a noisier estimate waited for calmer wind. Now 4 loops for all (RN revision 8); the 818 files
  flown under the rule are not used (new prefixes r4*). About 63 h of MATLAB.

## 2026-12-04 — LAW tests self-knowledge and accuracy; all four cloud tasks start (user)

- User (AskUserQuestion): LAW "Kiểm cả hai (Recommended)": LAW = LAW-SAFE (own-bound stop, e2cm / e0cm, CI lower > 1,
  e2cm danger <= 10 %) and LAW-ACC (L\* not significantly worse); RN revision 9.
- User: "lm hết đi" for the cloud work during RN: E2 theory predictions (written before RN results), a systematic
  literature check of E2's novelty, a real-log check (public PX4 logs, GNSS cut in replay for evaluation only), and
  the 3D port (S5).

## 2026-12-04 — E0's wind random walk flown at both values (user)

- Found before the RN run: the base mean-wind random walk q = 0.01 (params_default, ASSUMPTION, no source) is five
  times below PX4's EKF2_WIND_NSD default 0.05, so the E0 flyers may be over-confident by construction.
- User (AskUserQuestion): "Bay cả hai giá trị (Recommended)": e0p (NM and our path) and e0cm also fly with q 0.05;
  each competitor keeps its better q; LAW must hold against both e0cm. RN revision 10; +450 flights (4650, about 70 h).

## 2026-12-04 — every competitor at both wind q; four old flyers dropped (user)

- Found on the user's question "so sánh đúng ko": iaer, iaert, vb, vbt adapt R only, so their q is the same unsourced
  0.01. User (AskUserQuestion): "Thêm q 0.05, bỏ 4 cũ (Recommended)": they fly at q 0.05 on NM and our path; e2k1,
  e2k8, e2bc, e2cm20 are not flown (they decide nothing since OURS was frozen). RN revision 11; 5250 flights, about 80 h.

## 2026-12-05 — 3D competitor set made complete (user)

- User: "thì lên 3D cho đầy đủ vào" (after the question for the advisor: would a reviewer ask for more competitors).
- The 3D (S5) competitor set is:
  - the full PX4 EKF2-class baseline (as decided 2026-12-04);
  - IAE / VB;
  - E0 (ours without E2);
  - **ArduPilot's dead-reckoning failsafe** as a decision-layer baseline: a fixed timeout tuned on calibration
    segments, then return. It is computed from the same flights, so it adds no flights.
  - **an outage-replay Q tuner** (the Goodall 2009 / RL-AKF class).
- User (AskUserQuestion): "Giả mất GNSS, dò lưới (Recommended)" for the outage-replay tuner:
  - while GNSS is present, short practice outages are cut;
  - Q is chosen by grid search to minimise the end-of-outage error against the vehicle's own GNSS;
  - no RTK (the Pixhawk 4 sensor set is shared);
  - no DDPG, so no new toolbox (rule 1).
  - It is a competitor only; E2 itself still uses no simulated outages.
  - Each added flyer costs about 1/9 more of S7 / S8 run time; S6 sizes the runs.

## 2026-12-05 — simulations run on GitHub Actions

User: "từ bây giờ chạy sẽ là trên github thay vì octave, matlab, và vẫn phải báo cáo nội dung chạy xong cho t";
"ko được tắt mà tự tắt phải bật lại luôn, ko để ngủ khi đang làm việc". Every flight runs on GitHub-hosted
runners with MATLAB R2022b (`.github/workflows/sim.yml`, skills `gh-sim`, `gh-sim-report`); stopped runs are
resumed automatically (`ci/gh_sim.sh watch`); every finished run is reported to the user. Pilot: e2cm on the 15
interim segments identical to the user's MATLAB (324 columns, diff 0), about 90 s per flight. Stage GH
(`staged/env/GH_criteria.md`) checks every flyer before the runner's files are mixed with the user's.

## 2026-12-06 — Paper references: only reputable venues (user)

User: "check lại bài báo Q1 này phần reference chỉ dùng những tạp chí chất lượng, ko được dùng những tạp chí Q3 trở
xuống và ko tạp chí ko uy tín loại ngay"; "mdpi loại thẳng"; "xóa những tạp chí đểu, và chỉ dùng những tạp chí uy tín".
Rule (standing): the paper cites only Q1-Q2 (SCImago) non-MDPI journals of standing in the field, top peer-reviewed
conferences (CDC, ICRA, IFAC WC, ION, ISPRS), and primary non-paper sources where they are the only source of a value
(datasheets, standards, wind data, software, patents, PhD theses). A venue whose rank is not confirmed is not cited.
Removed entries go to refs/excluded.bib. Lists in refs/README.md.

## 2026-12-09 — 40 concurrent jobs and Codespaces (user)

User: "chạy lên 40job và dùng codespaces thay vì máy t, từ lần sau chạy". The student GitHub Pro is active: runs use
40 concurrent jobs by default (`sim.yml`, skill `gh-sim`); everyday work moves from the user's machine to Codespaces
(`.devcontainer/`: Python, Octave for quick checks; MATLAB only on the Actions runners). Nothing is run now.

## 2026-12-09 — Large-error corridors dropped (user)

User: "bỏ hướng sai số để sai số cách 100m là vô lý phải bỏ". The long-range direction with corridors W = 100 / 200 m
(true error allowed up to 50 / 100 m; decision 2026-12-01) is dropped: an error of that size is not a usable result.
Fact behind it (GH run 47549788985, 2D, 15 interim dev segments, `lh_features_rn.csv`): at W = 20 m (error <= 10 m)
every flyer goes a median 75-88 m after the entry (e0cm 88, e2cm 84, iaer 81, vb 81), so with IMU, magnetometer and
barometer only, a small error holds for a short distance and the algorithms do not separate there. The new direction
(what error, which information source) is open: the user decides; PLAN_v5's C1 chain on W 100 / 200 no longer governs.

## 2026-12-13 — Direction: keep the problem, make the limit and the safe decision the paper (the user: "giữ đề làm hướng 1")

- Searched for a way past the wind limit with the onboard sensors only (this session):
  - magnetic total field as a self-made map (MG0, 60 public Pixhawk 4 logs): WEAK, the same spot repeats to only
    ~800 nT (`staged/mag/MG0.md`);
  - ranging to one ground station: works in principle but is published (single-beacon navigation, single-anchor UWB)
    and needs added infrastructure; not chosen;
  - hop navigation (land, re-measure the IMU at rest, short IMU-only hops; HOP0 on 24 real liftoffs: 0.9 m median at
    10 s, 3.9 m at 20 s, WEAK, `staged/mag/HOP0.md`): **dropped by the user as unrealistic** (missions fly on; many
    places cannot be landed on).
- **Chosen (user, 2026-12-13): path 1.** The problem stays (onboard sensors only, no GNSS, no camera, gusty wind,
  continuous flight). The paper is: (C0) the physical limit — no estimator goes much farther, shown with the
  oracles on measured winds; (C1) the safe decision — E2 knows its own error, so it decides when to stop or turn
  back, at small tolerance; (C2) honesty; (C3) L\* at parity. The judged tolerance is small: W 20 (±10 m) main,
  W 50 (±25 m) logged; W 100 / 200 stay dropped (2026-12-09). Written as PLAN_v5 revision 2026-12-13 and RN
  revision 12; no run until the user names it.

## 2026-12-13 — Dev seed block 92801–92850 registered (S5)

Purpose, fixed before use: S5 unit and mechanics checks only (no segment flights, nothing judged). Checked unused (`git grep`). Taken so far: 92801–92804 test_p3n_*, 92805–92807 test_e3x, 92808+ T-P.

## 2026-12-13 — User answers: vertical wind, PX4 drag, tolerance, token budget
- Thrust model: not added (S5_Q1_thrust verdict NONE). E2 identifies the horizontal law only; vertical wind
  stays in the truth, common MIL ratio for every flyer, ratio swept as a sensitivity range.
- PX4 drag fusion (user: "nếu nó ko ổn bỏ mô hình lực cản"): if the T-e0p1 (B) check finds no clear bug that
  explains drag-ON doing worse, both PX4 variants fly and the judged competitor is the stronger of the two
  on the calibration set (fixed before S8), so the competitor is never weakened by a broken feature.
- Tolerance (user: no mission-specific value, use both): S8 judges ±10 m (W 20) as primary and ±25 m (W 50)
  as secondary, both pre-registered, plus the advantage-vs-tolerance curve. Not re-judged on RN data.
- Token budget (user): routine checking goes to GitHub (`.github/workflows/tests.yml` runs the S5 unit tests
  on every code push); code tickets go to nv-lap-trinh / nv-kiem-thu (sonnet), Opus only for design,
  criteria and judgement; one review layer (CI tests + planted-bug check) for small tickets; agent reports
  ≤ 15 lines; no polling monitors.

## 2026-12-13 — Director answers to T-K0 (S5_criteria.md)
- Vertical "common MIL ratio" = reading (A): σ_v keeps the value fixed when the filter is built (current code),
  identical for every flyer; not tied to E2's learned horizontal law. The ratio is swept as a RANGE sensitivity.
- Port band [1/3, 3] and ≤ 2/90 competitor non-entries approved as sanity checks (CHECK:), not result gates;
  the 0.6 spread behind the band is an assumption and is written as such.
- Seed ledger 92801–92850: used 92801–92810, 92815–92829, 92836–92850; free 92811–92814, 92830–92835 (L12).
- Before 5f, one ticket (nv-lap-trinh, after T-e0p1 commits, since it touches the same flyer-log files):
  log fields (em_entry, em0, law update count, dm_entry, r.out, r.cfg_sim, r.commit), a `cal_ok` export column,
  wider truth-isolation grep (e3_dragfit*, e3_air_velocity), the sim.yml `p3n` mode, s5_check.m / s5_eval.py
  with planted-bug tests, ci_summary 3D flyer names. Review by Engineering once.

## 2026-12-13 — User: compare the competitors as published (own bound, no scaling)
User: "cho nó dùng như thuật toán nó dùng thôi, rồi so với thuật toán mình dùng". S8 primary comparison =
every flyer as published, stopping on its own 95 % bound unscaled: safe distance AND lost rate (danger), at
±10 m (primary) and ±25 m (secondary). The equal-danger comparison (competitors' bound scaled by c chosen on
calibration days) stays as a secondary, generous-to-competitors check. Disclosure: set after seeing the RN
own-bound numbers below (descriptive, not RN gates; committed `rn12_eval.own`, 132 dev segments); S8 judges
only unseen test segments, criteria to be committed before S8.
RN own bound, W 20: e2cm 42.3 m / 0.8 % lost; e0p 41.6 / 3.8; iaer 42.9 / 6.8; iaert 42.1 / 6.8; vb 43.5 / 4.5;
vbt 42.9 / 5.3; e0cm 39.0 / 3.0. W 50: e2cm 101.7 / 0.8; e0p 75.9 / 15.9; iaer 73.9 / 22.7; iaert 75.9 / 19.7;
vb 75.1 / 20.5; vbt 75.7 / 19.7; e0cm 84.2 / 1.5.

## 2026-12-13 — Competitor settings after reading the full texts (MS99, SN09)
Full-text check (nv-tai-lieu, 7cf732f): `akf3_group_update.m` matches Mohamed & Schwarz 1999 eq. 18–21 (IAE-R)
and Särkkä & Nummenmaa 2009 Algorithm 1 (VB); no provable equation mismatch. Both published sources set the
window / forgetting by hand: IAE N = 20 epochs (Mohamed's dissertation, "suitable") but N = 100 in the journal
test (J. Geodesy 73, p. 200); VB ρ = 1 − e⁻⁴, 2 iterations (SN09 p. 3–4).
Decision (as published, user 2026-12-13): IAE flies with BOTH published windows, N = 20 and N = 100 epochs;
like PX4, the judged IAE is the stronger of the two on the calibration set (fixed before S8). VB keeps its
single published setting. Flyer config for N = 100 is added with the S6 flyer list.

## 2026-12-13 — T-K1 done (pre-5f wiring)
- `s5_check.m` stays in `checks/` (CLAUDE.md: check scripts live in checks/); S5_criteria §5's path is read as checks/.
- S5_criteria §5 item 5 `struct('flyers', {...})` is read as `{{...}}` (a cell field, not a struct array), as the workflow does.
- Seed ledger 92801–92850: 92830–92831 are used by test_e3p_cal, 92811–92812 by test_p3n_s5log (correcting L12):
  free now 92813–92814, 92832–92835.
- The 5f/5g verdict needs the green CI tests run id for C4a/C4b (`--tests-green`), else INCOMPLETE; check D
  (determinism) runs by hand with the 5f files as ref_dir.

## 2026-12-14 — 5f fixes (user: "sửa đi rồi chạy lại 5f")

- L18: the planned fix (T_extra 1200 s) is impossible: the measured wind segments are 1600 s long (`data/s3_wind.mat`,
  150 x 3 x 32000 at 20 Hz), the same for every split. Instead the final pass ends at the last draw and the cut is logged
  (`events.pass_cut`, flights-table column `pass_cut`). A cut of at most about 120 s leaves at least 480 s of final pass;
  a flyer still inside a corridor at the cut becomes a censored row, which S5 C5c (cen = 0) and later stages report. No
  criterion changed.
- L19: the PX4 port never restarted GNSS after an outage longer than 7 s (a port bug, not a PX4 property). Fixed to the
  PX4 v1.15.4 rules (restart at the first sample with a velocity / position reset; reset after a fusion timeout). Both PX4
  variants stay in the flyer list; the 2D result is not affected (2D PX4 is a different code path).

## 2026-12-14 — Wind QC (WQC)

User approved a pre-committed wind QC (VM97/EddyPro despike + stuck-value rule, `WQC_criteria.md`), applied to all
150 segments. 6 WFIP2 segments rejected (stuck). G3 FAIL on 92772 (one 199.6 m/s sample); the user rejected it.
Cleaned data in `data/s3_wind.mat`, original in `data/s3_wind_raw.mat`, flags in `data/s3_qc.csv`; `p3n_run`
refuses rejected seeds. rn_pre / 5g: 92775 -> 92776. RN 2D numbers came from uncleaned data (noted in reports).
The future test build (S8) must apply the same `wind_qc.py` before use.

## 2026-12-14 — S6 / C0 answers

User: iaert100 flies (both published IAE windows for iaer and iaert); a wind-only flyability rule fixed before S7;
the C0 init oracle knows the full state at the loss (position and velocity included). Director: run budget 12 h;
two "stronger" scores (own-bound for C1, L20 for C3 / C0). Q3 waits for the raw-data inventory.

## 2026-12-14 — S7/S8 wind build (S7_data_criteria.md)

Director, on the recommended options (the user may overrule): flyability rule H (steady wind <= 14.68 m/s from the
45 deg PX4 tilt limit, 1 s gust thrust <= 4 x 52.70 N; removes 4 of 143 dev segments); cap 8 segments per source-day;
S7 may reuse dev days (not dev segments); WFIP2 z21 21 m only (deviates from WD_plan.md section 7: same sensor as
the dev bank; the scarcity is strong days, not sensors); S8 blinding procedural + separate data branch + checks B1-B7.

## 2026-12-14 — Main claim at equal safety; PX4 accel-bias limit 0.8 (user)

- **Main claim (user: "thận trọng quá không được, vừa đi xa vừa cẩn thận đủ")**: at equal safety E2 flies farther. Each
  flyer's own 95 % horizontal bound gets one scale c (shrink or inflate, grid 0.5:0.1:4) calibrated on S7; S7 lost target
  <= 3.33 % (20/600, delta 0.10) so that S8 lost <= 5 % with ~92 % probability (`S78_criteria_draft.md`). The own-bound
  stop (c = 1) is reported as secondary. Replaces the 2026-12-13 own-bound main measure.
- **Safety map per flight** (flyer-side wind features before the loss -> c per flight): pre-registered SECONDARY result.
- **No drag-calibrated IAE / VB variants** (user: "Không"). Fairness argument rests on the ablation e2cm vs e0cm and on
  competitors as published; the paper states that E2's lead over IAE / VB includes the figure-eight drag calibration.
- **PX4 EKF2_ABL_LIM = 0.8** (user: "Đặt 0,8"), the parameter's maximum (module.yaml:1179, range 0-0.8, default 0.4).
  L25 diagnosis: the truth accel bias is drawn over the datasheet tolerance (+-0.785 m/s^2, no pre-flight calibration),
  the 0.4 default clamps the bias state, the vertical channel runs away and the vehicle flips; real PX4 avoids this with a
  pre-flight accelerometer calibration and an online bias learner outside the EKF, which the port does not have. Not a
  port bug. Reproduced on dev seed 92664 (Octave): limit 0.4 flips, 0.8 holds altitude within 2.3 m.
- Technical choices taken from the draft's recommendations: one global c per flyer and W; DEFF day-clustering margin;
  E2 must beat each of the 5 competitor families (lower CI of the paired ratio > 1.00); non-entry counts as lost.

## 2026-12-14 — E2 v2 base: GNSS velocity fused for E2 and its non-PX4 competitors (director)
PX4 diagnosis (120 dev logs): the e3x base fused the GNSS position only; velocity error at the loss E2 0.57 m/s vs PX4 0.12 m/s (59/60).
E2 v2 (f731da2) fuses the GNSS velocity in new files (e3x_step_v2.m, akf3_step_v2.m); the SAME base is given to e0cm2, iaer2, iaert2,
iaer1002, iaert1002, vb2, vbt2, so any E2 lead comes from the wind law, not the base. This gives the competitors a sensor, it does not
change their algorithms (user 2026-12-13: competitors as published). R_vel = the receiver-reported speed accuracy sacc (the sensor
model's own report, never truth), without PX4's 0.3 m/s EKF2_GPS_V_NOISE floor: that floor is a PX4 tuning, kept in the PX4 port only.
The user rejected "E2 plugged into PX4" (reviewers would call it a combination); E2 itself must beat PX4 drag-off at equal safety on
dev (gate DG, criteria committed before the run) before S7.

## 2026-12-14 — Main claim: E2 identifies the wind regime itself and uses a regime-dependent safety scale (user)
User: no single safety scale for all winds; in real flight the drone cannot know "light / moderate / strong" in advance, it feels
the force first, so it must LEARN to identify the regime from what it senses ("phải cho nó học thì thuật toán mới biết được nhận diện").
- Regime identification is part of E2 itself (its in-flight wind law: sigma, T, q, plus its own mean-wind estimate and tilt at the loss),
  never the truth class labels light / moderate / strong of the data bank (those stay for reporting only).
- The grouping and the per-group scale are LEARNED on calibration flights only (S7; for a dev gate, cross-fitted by day halves), then
  frozen; in flight the drone assigns itself to a group from what it sensed; each group must keep lost <= the safety target on its own.
- The law is re-identified every 10 s over the window, so the regime follows the wind's phases up to the loss.
- Competitors (PX4, IAE, VB) do not identify the wind (user: "các thuật toán đối thủ làm gì có"): they keep their own bound with one
  calibrated scale, as before. Replaces the 2026-12-14 "one c per flyer" main claim for E2; the one-c result for E2 stays logged.

## 2026-12-14 — S7/S8 main claim: E2 v3 with ONE calibrated scale; regime scale secondary (user, after DG2)
DG2 PASS (analysis/staged/env/DG2_dev.md): e2cm3 regime / e0p_def 1.205 [1.064, 1.357]; but e2cm3 one-c / e0p_def 1.227 [1.068, 1.375],
regime / one-c 0.982 PAR, placebo groupings equal. The L28 root fix made E2's bound even across wind classes (NEES60 1.3 / 0.85 / 1.4),
so one scale fits. User: "Dùng hệ số chung đi".
- Main claim at S7/S8: E2 = e2cm3 with one scale c calibrated on S7 (lost <= 3.33 %), vs every competitor with its own one c.
- The self-identified regime scale (DG2 rule, learned on S7) is a pre-registered SECONDARY result; so is own-bound (c = 1).
- Flyer set at S7/S8: e2cm3, e0cm3 (ablation), the v2-base competitors (iaer2, iaert2, iaer1002, iaert1002, vb2, vbt2), e0p, e0p_def.

## 2026-12-20 — S7/S8 criteria final (S78_criteria.md; Research, before any S7 flight)
Main: e2cm3 one frozen c (S7 lost <= 20/600 at DEFF 1; DEFF margin kept, so the allowed count falls if S7 shows day clustering) vs the S7-chosen stronger member of
each of 3 families (PX4, IAE of four, VB of two); P1 = lower end of the day-cluster 90 % interval > 1 for all three, P2 = e2cm3 S8 lost <= x_max (32 of 600).
Secondary: regime scale (DG2 rule imported, frozen on S7, no margin), own bound c = 1, W 50, ablation e2cm3/e0cm3, by class. Dropped from the draft: per-flight map,
oracle-class c, half-split check, 95 % bound, five families. `tests.yml` now runs `test_s78_eval.py` (it was not run on CI before). Open for the user: S8 storage and release guard.

## 2026-12-20 — S7 M8 amended, re-judge the flown S7 tables (user: "Sửa ktra m8")
S7 mechanics failed only M8, from two artefacts of mapping DG2's check to 600 flights: the distinct-share arm (law_T 120 distinct of 600, eta^2 0.009)
and a boundary law (sig = 0) of the ablation e0cm3 on 94206. Amendment `S78_criteria.md` Section 12: distinct >= 32 (DG2's count), sig = 0 allowed for
e0cm3 only. No flight re-flown; no scale or ratio had been computed before the amendment.


## 2026-12-22 — IAE / VB competitors also on E2 v5's base, before S8 (user: "Làm IAE VB nền mới")
S7 compared e2cm5 (strapdown base) with IAE / VB flyers still on the v2 base, so part of its lead over them is the base, not the wind law (e0cm5 alone is
about 1.2 above iaer1002, in-sample). New flyers iaer5, iaert5, iaer1005, iaert1005, vb5, vbt5 (`AKF5_design.md`, `estimator/akf5_step.m`): published adaptive block
unchanged, prediction of e2cm5. Code and tests only; the S7c flights and the criteria amendment need the user.
- Amendment A1 (Holm, W 20 and W 50 co-primary) is no longer recommended by the director: it was written for e2cm3, which only tied PX4 at W 20. The
  pre-registered plan (W 20 main, W 50 secondary) stays unless the user decides otherwise.

## 2026-12-22 — S7c done: opponents for S8 are iaer1005, vb5, e0p_def

S7c MECHANICS PASS (run 50967490169, `staged/env/S7c.md`). `S7_calib_v5b.json` is the frozen file for S8. Chosen members: IAE iaer1005, VB vb5 (both on E2's base), PX4 e0p_def.
S7 (in-sample) lead of e2cm5 at W 20: 1.21 / 1.21 / 1.28. Nothing was re-tuned.

## 2026-12-22 — S8 postponed; RL (real flights) done first: PASS

User: "Kiểm dữ liệu bay thật". RL-1 PASS on 99 real Matrice 100 flights, 8 unseen days (`staged/env/RL.md`): E2's in-flight wind law sizes the position error honestly (86 % inside its own 95 % bound at 30 s) and
follows the day's wind; the plain wind std ranks flights as well on these short logs. Next proposed: the 3D ceiling (C0) on the v5 base, then the fixed-stop rival and sensitivity in the S8 criteria.

## 2026-12-22 — C0 (3D ceiling) moved to the v5 base; code, tests and criteria only

User: "Làm mức trần 3D". New oracle flyers `e2oi5`, `e2of5` = `e2cm5` + the truth read at the final loss (O-full: also the future wind). The oracle now also knows the wind of the instant at the loss, as the user
approved on 2026-12-14. Tag `c0d`: 139 V5 dev segments x 6 flyers = 834 flights, criteria `C0_criteria.md` Section 7, evaluator `experiments/ml/c0_eval.py`. Real flyers unchanged; no flight until the user names the run.

## 2026-12-22 — c0d flown (user "Bay lượt c0d"): mechanics FAIL at M5, STOP
Run 51024195443, 834/834 flights. M5 asked exact equality; the oracles differ from `e2cm5` before the entry by round-off only (max relative 6.1e-12). No ratio was read. `analysis/staged/env/C0d.md`.
Open for the user: relative 1e-9 (as `GH_criteria.md`) in M5, then evaluate the same tables, no new flight.

## 2026-12-22 — c0d second evaluation (user "Sửa m5 đi"): mechanics PASS, O-init is not a bound, STOP
R2 = O-init / `e2cm5` = 0.858 [0.807, 0.914] at W 20 on 139 dev segments. Cause found by read-only diagnosis: over-trusted drag measurement with a too slow wind law (`C0d.md` Section 3). The distance of `e2cm5` to the best possible is still unknown.
Open for the user: repair the oracle once (option A) or drop the ceiling claim (option B).

## 2026-12-22 — Oracle repaired once; simple rules and two changed conditions added before S8
- User: "Làm đi" to steps 1 and 2 (code, tests, criteria; no flight).
- The oracle's fault was its drag measurement pulling a correct velocity after a wind law that is too slow. Family off / x2 / x3 fixed in `C0_criteria.md` Section 9; pre-gate PASS on 3 fresh streams. One repair only.
- S8 gets two rival stop rules as secondary results (`S78_criteria.md` Section 16), frozen in `S7_rivals.json`. Known already: on E2's own estimator the 60 s wind rule ties E2's own bound.
- Two sensitivity runs designed (Section 17): IMU at datasheet maxima, +20 % mass, S7 scales frozen, dev segments.
- Waiting for the user: the runs `c0e` (556), `cimu` and `cmas` (695 each), and the approval of Sections 16 and 17.

## 2026-12-22 — Ceiling (C0) dropped
- Run c0e: mechanics PASS, no oracle of the family is a bound (best 0.858 [0.807, 0.914] of ours at W 20). By the rule of `C0_criteria.md` Section 9 the ceiling leaves the paper; no second repair (`C0e.md`).
- PLAN_v5 listed C0 as a contribution: that contribution is withdrawn. The paper stands on E2 at equal safety (S8), the wind-law ablation and the real-flight check.

## 2026-12-22 — Four-role review before S8: S8 on hold (recommendation, waits for the user)
- User: "cần 1 đội để phản biện ngay khi những gì đã làm khoa học". Result: `analysis/staged/env/PRE_S8_REVIEW.md`.
- Main finding: every 3D rival and the ablation fly an untuned wind law; the q 0.05 rivals approved on 2026-12-04 were dropped in the 3D port without a decision (L32). The S7 leads may shrink.
- Open for the user: the fair-comparison dev run `fc` (code, tests and criteria first, then the flights).

## 2026-12-22 — Fair comparison `fc` designed (user "Làm lượt fc": code, tests, criteria; no flight)
- 12 rivals, one change each: constant wind laws q 0.05, q 0.10, S7 median, S7 pooled on `e0cm5` / `iaer1005` / `vb5`; `iaer1005` on E2's calibration path; the PX4 port with a clean magnetometer. `FC_criteria.md`, reading fixed in Section 4.
- E2 is unchanged. 139 dev segments x 13 flyers = 1807 flights. The user named the run the same day ("bay lượt fc"); MATLAB tests green on b21161c (193 tests).

## 2026-12-22 — `fc` result: learning beats the best constant law tried (dev)
- Rule of `FC_criteria.md` Section 4: LAW AHEAD at W 20 (1.116 [1.060, 1.219]) and W 50 (1.254 [1.144, 1.473]); IAE, VB, PX4 AHEAD of their strongest member. Report `FC.md`.
- Follows: a gated S8 hypothesis e2cm5 / `e0cm5_pool`; the stronger rivals go to S7 before S8 (waiting for the user). E2 unchanged.

## 2026-12-23 — S7 for the 6 stronger rivals, P3 and the equal-distance loss rate (user "Lam du")
- `S78_criteria.md` Section 18, written before the flights: 3600 S7 flights (`e0cm5_pool iaer1005_pool iaer1005_q10 vb5_pool vb5_q05 e0p_def_cm`), version v5c, P3 (learning against the strongest constant law) gated behind P1 and P2,
  S9 (lost flights at equal distance) as a secondary result. P1, P2, E2 and the margin unchanged.
- Result (`S7d.md`): PASS, `S7_calib_v5c.json` is the calibration of S8. S8 opponents IAE `iaer1005`, VB `vb5`, PX4 `e0p_def_cm`, law twin `e0cm5_pool`. S8 waits for the user (strong wind).
- Strong-wind diagnosis (user "Lm đi", 2026-12-23): `STRONG_diag.md`. Proposed, NOT approved yet: rival `e0p_def_hd`, E2 v6.

## 2026-12-23 — Same-sensor PX4 rival built; E2 v6 as proposed withdrawn (user "Lm đi": code, tests, criteria; no flight)
- `e0p_def_hd` (PX4 port with E2's heading sample, PX4's yaw equation): `S78_criteria.md` Section 19, version v5d. The P1 opponent stays the strongest PX4 whatever its compass; `e0p_def_hd` is the named comparison with equal sensors.
- The law-fit repair is not built: the true wind law gives nothing in strong wind in the model (`STRONG_diag.md`, second pass). A v6 is built only if the diagnosis run `rec5` supports its cause (`REC5_criteria.md`).
- Waiting for the user to name: the runs `s7e` (600 S7 flights) and `rec5` (40 recorded dev flights).
- User "Chạy đi" (2026-12-23): both runs flown. `rec5` NOT SUPPORTED -> no E2 v6 (`REC5.md`). S7e FAIL, mechanics of the new rival (`S7e.md`, L38, L39); nothing repaired, `S7_calib_v5c.json` stays. Waiting for the user: one repair of the rival or dropping it.
- User "Sửa PX4 một lần" (2026-12-23): code, tests, criteria (`S78_criteria.md` Section 19b). Next, when the user names it: the dev gate, 139 flights of `e0p_def_hd`. A second failure drops the rival for good.
- User "Bay dev PX4 mới" (2026-12-23): 139 dev flights flown (run 51316174583). The script prints GATE FAIL on H2 through a coding mistake; the written H1-H5 are met (`HDG.md`, L40). Nothing changed. Waiting for the user: correct H2 in `hd_gate.py`, judge the same files again, then S7e again (600 flights).
- User "Sửa H2 rồi bay S7" (2026-12-23): H2 corrected, the 139 dev flights judged again: GATE PASS. S7e flown again (600 flights, `S78_criteria.md` 19 and 19b).
- Wording of the problem (user 2026-12-23: "đâu nhất thiết trong gió giật, gió các loại chứ"): the paper says "wind that differs from day to day, light to strong", not "gusty wind"; `PLAN_v5.md` line 7 is read this way. S7 holds 200 light, 200 moderate, 200 strong segments. No criterion changes; the strong-wind limit stays stated.
- S7e flown again (2026-12-23, run 51318972231): mechanics PASS, `S7_calib_v5d.json` frozen (`S7e2.md`). In-sample W 20: E2 / same-sensor PX4 1.237, strong wind 1.075. Waiting for the user: S8 preparation (Section 16, blinded test wind on a new branch `data-s8`, release guard, L34), no flight.
- User repeats (2026-12-23): no real flights of their own. Real evidence stays public data: the Matrice 100 set (`RL.md`, wind law only) and, proposed, stage S10 of `PLAN_v5.md`: the full E2 and the PX4 port on public Pixhawk 4 logs (Flight Review, CC-BY, IMU about 200 Hz) with GNSS cut in the log. Not started; waits for the user.
- User "Khảo sát log PX4" (2026-12-23): 240 public Pixhawk 4 logs opened, 23 usable, 14 of 120 vehicles; verdict NOT ENOUGH (`RP_survey.md`). No estimator run. Waiting for the user: the same survey on Pixhawk 6C / 6X, or S8 preparation.
- User "Khảo sát 6C và 6X" (2026-12-23): 480 logs, 23 of 240 vehicles usable, NOT ENOUGH (`RP2_survey.md`); public PX4 logs closed as a source for the main comparison. Next: S8 preparation, waits for the user.
- User "Chuẩn bị S8" (2026-12-23), to the list: S8 run code and release guard; blinded test wind on a new branch `data-s8`; simple stop rules as in S78 Section 16; Goodall tuner dropped in writing; criteria for a linear-drag truth case.
  No flight. Rules: `S78_criteria.md` Section 20 (written before any test-day fetch).
- S8 preparation done (2026-12-23, `S8_prep.md`): sealed wind on `data-s8`, guard, judges, rehearsals PASS. S8 is flown only when the user names it.
- User "Bay S8" (2026-12-23): S8 released (`ci/s8_release.json`: criteria 5f12404, code b15d115, `tests` run 51341354407 green on that commit). One run, 6000 flights.
- **S8 judged (2026-12-24, run 51343645545, `S8.md`): P1, P2, P3 PASS.** W 20: E2 / IAE 1.195, / VB 1.192, / PX4 1.120, / best constant law 1.084; lost 2.5 %. Against us: `e2cm5:wstd` 0.951 [0.928, 0.974] at W 20 (Section 16.4 wording applies), strong wind a tie with PX4 `cm` and with the constant law. The test set is used up; no later tuning on it. Waiting for the user: literature review and paper.
- User "Kết quả chưa đủ mức lm hài lòng" (2026-12-24), after S8. S8 stays the official result of E2 v5 and is not re-judged. Exploration on S7 only (`analysis/diag_next/stop_rule_headroom.*`): no stop rule built from what the drone knows at the loss
  (own bound, wind std, both, a regression on six features) goes more than about 4 % farther than E2's own bound on the same filter, so work on the stop rule is not worth a new version.
  Open proposal (HYPOTHESIS, waits for the user): E2 v6 = v5 + the three-axis compass that the strongest PX4 rival already has, and the same compass for IAE / VB. On S8 that compass alone gave PX4 1.10 (W 20) and 1.14 (W 50).
  A new claim needs a new blind test: test days not used by S8 are 103 WFIP2 + 15 ASIT, but only about 3 day-equivalents of strong wind, so a new strong-wind source is needed.
- User (2026-12-24): the paper needs a breakthrough or a special contribution, not only a gain in strong wind. Explored the same day, no flight (`analysis/diag_next/`):
  - **No calibration at all** (every filter stops at its own 95 % radius, c = 1). S8, +-10 m (pre-registered secondary S2): E2 loses 5.2 % (nominal 5 %) at 94 m, IAE 10.5 %, VB 9.3 %, PX4 0.7 % at 61 m; E2 / PX4 1.53. +-25 m (descriptive, not registered): E2 8.0 %, IAE 22.7 %, VB 19.5 %, PX4 0.5 %; E2 / PX4 1.90.
    Limits: E2 is above 5 % in strong wind (8 %) and at +-25 m; E2 and PX4 are not at equal safety here.
  - **Scale found in one wind, flown in another** (S7 only, exploratory): MoTUS -> other sites at +-25 m: IAE 27-33 % lost, VB 25-31 %, constant law 13-19 %, E2 6.5-7.2 %, PX4 cm 4.3-7.2 % (but 122-126 m against E2's 168-186 m).
  - **Speed after the loss** (free since the user's decision of 2026-11-30, never flown in 3D): the only lever with a pilot gain near 2 (`SPD_pilot.md`, 2D, 3 segments, 5 -> 10 m/s: 1.7-3.0; for every flyer).
  - Proposal, HYPOTHESIS, waits for the user: "the drone itself decides how far AND how fast, with no calibration". First a dev run on the 139 segments at 5 / 8 / 11 m/s, criteria first; rivals at their best fixed speed. A new claim needs a new blind test.
- User "Lm đi" (2026-12-24), to "may I write code and criteria for E2 choosing its own speed after the GNSS loss, no flight?": stage SPEED built, NO flight. `SPEED_criteria.md`, `p3n_speed_plan.m`, flyers `<flyer>_v05/_v08/_v11/_v14/_va`,
  tag `spd` (4587 dev flights), `spd_eval.py`. Without the suffix every flight is bit-identical to before.
  - Plan check on 40 recorded E2 states: E2 picks 14 m/s on 33, 11 on 4, 8 on 3. The choice itself may add little (HYPOTHESIS); rule G4 decides whether "E2 chooses its speed" may be claimed at all. Rivals fly the same speeds and may use their own hold rule.
  - GO allows only a new calibration and a new blind test. Waiting for the user: the dev run `spd`.

## 2026-12-24 — No redundant (four-axis) accelerometer; wait for run `spd`
- User asked for a four-axis accelerometer so that the drone flies better, then, after the numbers below, chose "Chờ kết quả spd". Nothing was changed in the code.
- A fourth skewed axis is one redundant measurement: noise per axis x 0.866 (tetrahedral layout, computed), and it can reveal a failed sensor.
- Noise is not what limits E2: accelerometer noise 150 -> 210 ug/sqrt(Hz) together with a worse gyro moved the distance by a median 0.5 m at W 20 (`COND.md`); the exact state at the loss gives 148 m against 156 m, the future wind as well 791 m (`C0d.md`, `C0e.md`; dev, medians of L*).
- A far better IMU class did help in the old 2D study (STIM300, 48 s against 31 s at W 20, partly assumed values, `escape_feasibility.md`), but every rival would gain too. Not planned.
- Run `spd` (51490229246, commit a160ea6) was started on the user's "Chạy đi" of the same day.

## 2026-12-24 — Can the algorithm know the wind a short time ahead? (user's question; exploratory, no flight, nothing changed)
Scripts and output: `analysis/diag_next/wind_preview_model.py`, `wind_forecast_skill.py`, `wind_future.txt`. One-axis model on the 139 dev winds, not 3D flights.
- What it would be worth: with the true wind of the first 10 / 20 / 30 s after the loss, the median distance to a 10 m error at 5 m/s goes from 154 m to 193 / 244 / 291 m. 3 s give nothing.
- Forecast from the past: E2's identified law is already as good as the trained models. Mean wind over the next 10 s, rms error: law 0.59, linear model 0.60, boosted trees 0.61 m/s (trained on 280 calibration segments, days shared with the dev set removed); the same picture from 1 to 60 s.
  Limits: the past is the true wind (optimistic for all); the law was identified inside the same segment.
- Other sources (a lidar, a wind mast or a second drone upwind with a radio link) break "onboard sensors only" (user, Path 1). Not planned. Flying faster uses the same known seconds for more metres: run `spd`.

## 2026-12-24 — Stage SPEED flown and closed: STOP
- User: "Chạy đi" (run `spd`, 51490229246, 4587 dev flights). Mechanics PASS. G0, G1 (2.05 [1.87, 2.30]) and G3 met; **G2 not met** (IAE 0.975 [0.905, 1.116], VB 1.004 [0.903, 1.129] at +-10 m). G4 and G5 level. Report `analysis/staged/env/SPEED.md`.
- By the rule written before the run: no speed version, no claim that E2 chooses its speed, the paper is written on S8. The +-25 m lead (about 1.3) is descriptive and may not become the judged width after the fact.
- Proposed next, waits for the user: the exploratory S7 finding "a scale found in one wind fails in another for IAE, VB and the constant law, hardly for E2" (line "Scale found in one wind" above; at +-10 m, MoTUS -> other sites: IAE 17-19 % lost, VB 15-19 %, constant law 8-15 %, E2 5-7 %, PX4 3-5 % but 81-83 m against 93-99 m),
  checked on the 6000 flights of S8 with rules written before the analysis, no new flight. S8 has been opened, so the paper must call it a secondary, after-the-fact analysis.
- User: "Kiểm vùng gió lạ" (2026-12-24). Rules committed first (d8ccb29), then judged once on S8: **WEAK** at both widths: C1, C2, C4, C5 met, C3 not (`XSITE.md`). By the rule: one paragraph in the paper, labelled secondary, not the headline.
  Correction of what the user was told before: the loss of 15-19 % is that of the PUBLISHED IAE and VB; the strengthened ones lose 7-9 % at +-10 m.

## 2026-12-24 — Search for a contribution nobody has made (the user: "phải có đột phá chưa có 1 ai từng nghĩ ra"); exploratory, no flight
- Two candidate information sources that do not need GNSS, a camera or a ground station, to be tested on measured wind only, before anything is proposed as a result:
  (A) **air temperature and vertical wind as witnesses of the horizontal wind change**: they are correlated with the horizontal gusts (turbulent heat and momentum flux), the drone can measure them after the loss, and the filter can learn the joint law while GNSS is there;
  (B) **differential wind**: another vehicle or the operator's station with GNSS sends its wind change, as DGPS sends its error (this one leaves "onboard sensors only", Path 1; it needs the user's word).
- The wind archive of WFIP2 now refuses the account (403, explicit deny). Not worked around.
- New open sources (CC BY 4.0), split fixed here BEFORE any file is opened (rule R4): Nafingalm 2025 (Zenodo 19609145), ISABEL (Zenodo 16357742), PIANO (Zenodo 5795430). A day belongs to **test** when the first byte of sha256("<source>|<YYYYMMDD>") is odd, else to **dev**; source names `nafingalm25`, `isabel`, `piano`. Test days are not opened.
- User, same day: "dugf thêm 1 drone khác hay trạm gió thì ko phải chủ đề". **Candidate (B), differential wind, is dropped, untested.** Only onboard information counts (Path 1). PIANO, chosen for (B), is not fetched. (A) goes on.
- **(A) temperature and vertical wind: too weak, not pursued.** Nafingalm dev days (20 days, 430 h, 5 m above a valley floor, light wind, median 1.9 m/s): with ideal knowledge both together explain a median 11-19 % of the along-wind and 1-7 % of the cross-wind variance at periods of 8-300 s,
  that is an error ratio of at best 0.90-0.95 along and 0.96-0.99 across. One site only; strong wind not tested (ISABEL and ASIT were not opened). `analysis/diag_next/temp_vertical_coherence.*`.
- **(C) A formula for the flown distance, promising, HYPOTHESIS (S7 and dev flights, no S8 number, nothing registered).** Input: only the three numbers E2 identifies before the loss (sigma, T, q), speed and tolerance; the covariance of a one-axis filter gives the time at which the rms error reaches the tolerance. `analysis/diag_next/range_formula.*`.
  - 60 group medians (S7 600 flights; dev 139 x 4 speeds; +-10 and +-25 m) lie on flown = 1.13 x formula^0.98, scatter 15 %, 118 to 1265 m. S7: median flown / formula 1.02 (+-10 m) and 1.04 (+-25 m), per class 0.92-1.15, per site 0.99-1.19.
  - Against it: much of the range 118-1265 m comes from speed and tolerance; from the wind alone the formula spans a factor of about 2 and the flights 2.5 at +-10 m. For ONE flight it is a weak predictor: middle half 0.82-1.31 of the formula (one median law for all: 0.82-1.52),
    rank correlation 0.63, the same as the plain wind std of the last 60 s (which has no absolute scale). In strong wind 0.31.
  - One sensor constant (QA) had been fitted to an error curve of dev flights of another filter; a factor of 2 either way moves the ratio to 0.85-1.21. The drag slope does not matter.
  - Wording: a PREDICTION, never "the limit" (the ceiling was dropped by the rule of C0, `C0e.md`). Quick web searches found no such formula checked against flights; not a literature review.
  - Proposal, waits for the user: "predict first, fly afterwards": the formula and its distances for wind from places never used are committed before the flights; the criteria first, no flight without the user's word.
- User's question (2026-12-24): does it fly farther, could the drone learn the wind and pick a fitting speed, which the others cannot? Checked on the existing dev flights of `spd` (exploratory, scales in sample, no rule; `analysis/diag_next/just_enough_speed.*`): mission = go D metres, error at most the tolerance, slowest speed whose own stop distance reaches D, else do not enter; at most 5 % of the entered missions lost.
  - **Picking the speed gives E2 nothing special:** +-10 m completed 70 % (constant law 71, IAE 62-66, VB 62-66 %); always flying 14 m/s completes more for every filter (E2 87 %). In line with SPEED: STOP; no claim that E2 chooses its speed.
  - What the wind knowledge does change is which missions are accepted. Always 14 m/s, completed at +-10 / +-25 m: E2 87 / 86 %, constant law 77 / 79, IAE 72-78 / 48-65, VB 73-74 / 48-59, PX4 73-85 / 50-57 (PX4 numbers of this run are unfair to it, `SPEED.md`). HYPOTHESIS; to be a registered measure of the proposed "predict first, fly afterwards" test if the user agrees.
- User: "Viết luật phép thử" (2026-12-24): write the rules of the test "predict first, accept or refuse the mission, then fly"; no flight. New place added to the day split above BEFORE anything of it is opened: Hartheim forest tower, 29 m, 20 Hz (Zenodo 18769325, 18758702, 18743639, 18712865, 18713191, 18709856; 2020-2025), source name `hartheim`, same sha256 rule.
  Allowed before the test, for both halves: the half-hour mean wind of its summary files (the kind of day list already used for WFIP2, ASIT and MoTUS). Not allowed for test days: any raw wind.
- Hartheim holds almost only light wind (half-hour means at 20 m: median 1.7, p99 5.3, max 8.4 m/s), so a third new place is added, split BEFORE anything is opened: FINO1, North Sea platform, sonic at 40 m, 10 Hz (Zenodo 15826678 = 2007 -> **dev**; 15826899 = 2008 -> **test**; CC BY 4.0). `WD_plan.md` had listed FINO1 as "not usable" for a record with spectra only; these two records hold the time series.
- **PREDICT rules committed (`PREDICT_criteria.md`), no flight.** 360 new segments: Hartheim, ISABEL, FINO1 2008, 120 each, seeds 97001-97360; E2's predictions locked on GitHub before the outages are flown; ten S8 flyers, frozen; +-10 m judged. Expected and written down: "second contribution", because the simple 60 s wind-std rule already ties the formula on S7. First ticket: prior-art search, before any code or flight.
- User (2026-12-24), after hearing that PREDICT would most likely be a second contribution and is about 6 % behind the simple stop rule on S7 at +-10 m: "nếu đoán trước ko đóng góp gì thì thôi chưa cần làm gì". **PREDICT is parked:** no prior-art search, no code, no wind build, no flight. The rules, the evaluator and the day splits stay as committed; no wind of the new places was opened, so the test can still be run later as written.
- User (2026-12-24): "check thử xem mấy thuật toán so sánh kia, trong bài nó dùng làm gì, và nó có thắng nhiều trong bìa nó ko", then **"Thêm Crocoll"**: rules and code to add the quadrotor vehicle-model navigation of
  Crocoll (KIT 2015) on E2 v5's base; no flight. Done: `CRC_criteria.md`, flyers `crc5`, `crc5n`, `crc5n_pool`, `crc5x_pool`, tag `crc` (695 dev flights), `crc_eval.py`. The dissertation was reread (Sec. 6.3-6.5): the drag is
  estimated from take-off on, so a first draft that learned it only after the loops was discarded before any flight. S8 stays closed for E2; the rival would be reported as added after S8.
- User (2026-12-24): "Bay lượt crc" -> run 51583867276, 695 dev flights. **CRC: AHEAD at both widths** (`CRC.md`): E2 / strongest Crocoll build = 1.126 [1.067, 1.203] at +-10 m and 1.276 [1.142, 1.486] at +-25 m. That build
  equals E2 without wind learning (0.99), so the lead is the learned wind law. The three weaker builds have a negative drag scale on 5 / 3 / 2 of 139 flights; disclosed, does not touch the reading. Waits for the user:
  `crc5x_pool` and `crc5n` on S7 (scales), then on the S8 segments as a rival added after S8.
- User (2026-12-24): "đóng góp mỗi phần học gió khá là ít", then "có cái gì chưa có ai làm, và mình làm tốt hơn or cải thiện từ bài khác mà bài mình tốt hơn". Prior-art search (`LIT_E2.md` Section 5): the gap that E2 fills is
  named and left open by Crocoll (2015) and by the EPFL patent US 9,978,285 (wind noise set by hand); nothing found that fills it. Proposed framing: "the gap they named, filled and tested"; it makes the flights of
  Crocoll's method on S7 and the S8 segments the key comparison. Waits for the user.
- User (2026-12-24): "Bay Crocoll S7" -> `CRC_criteria.md` Section 6 and `crc_s7.py` committed first, then the run (1200 flights, `crc5n` and `crc5x_pool`). The tolerance stays +-10 m (the user asked whether to raise it; answer:
  not after the results, the paper shows the registered curve T6 instead).
- **CRC on S7 (run 51598621013, 1200 flights): scales frozen (`CRC_S7.md`, `CRC_calib.json`).** E2 / strongest Crocoll build 1.088 [1.070, 1.106] at +-10 m, 1.259 [1.215, 1.306] at +-25 m, in-sample; strong wind 1.00 / 1.03.
  Waits for the user: both builds on the 600 S8 segments (1200 flights), a rival added after S8.
- **User: "Bay Crocoll S8" (2026-12-24).** Both Crocoll builds on the 600 S8 segments, 1200 flights, once; rule `CRC_criteria.md` Section 7, evaluator `crc_s8.py`, second pre-registered request in `ci/s8_guard.sh` (own release file).
  E2, its scales and the S8 verdict do not change. The paper says that this rival was added after the test set had been opened.
- **CRC on the S8 segments (run 51620735742, 1200 flights, complete): MECHANICS FAIL at check R, no verdict (`CRC_S8.md`).** The check compared two old S8 files that count lost flights by different rules; the new flights pass every check of their own.
  Waits for the user: repair of R only (L42). Not to be flown again.
- **CRC on the S8 segments judged after the repair of check R (user: "Sửa đi"): AHEAD (`CRC_S8.md`).** E2 / strongest Crocoll build 1.085 [1.068, 1.102] at +-10 m, 1.256 [1.214, 1.297] at +-25 m; strong wind level at +-10 m (1.005). Lost at the same 87 m: 2.5 % against 4.4 %.
  A paper number, with two notes: rival added after S8 was opened; one reference check corrected after the flights. No further rival run is planned; next is the paper.

## 2026-12-26 - Question of the user: add a pitot tube (air-speed sensor)? Examined, nothing changed
- One-axis error model on the measured dev wind (exploratory, no flight; `analysis/diag_next/airspeed_sensor_*.py`, output `airspeed_sensor_model.txt`). Median distance to a 10 m / 25 m error:
  drag only 154 / 302 m (3D E2 on S8: 156 / 305); with an unbiased 0.1 m/s sensor on both axes 154 / 300 m. No gain: drag already gives the air speed, the unknown is the wind after the loss.
- Without drag 125 / 188 m (3D PX4 port on S8: 130 / 169); without drag but with the sensor 151 / 292 m. So the sensor would mainly help the rivals that do not use drag.
- It helps only when the drag calibration is wrong: residual scale error 5 % (sd) 138 -> 146 m, 10 % 122 -> 134 m.
- 3D evidence in the same direction: the oracle that knows the state at the loss is not farther (148 against 156 m), the one that also knows the future wind reaches 791 m (`C0e.md`).
- A pitot tube reads only along its axis, 15 Pa at 5 m/s, and sits in the rotor flow. The novelty sentence says "without an airspeed sensor". Recommendation: do not add; mention it as an alternative in the paper.

## 2026-12-26 - Question of the user: what can be added without changing the content or the direction of the paper?
- User: "kiểu mà vẫn ko ảnh hưởng đến ndung bài hay chuyển hướng bài của t". So no new sensor, no change of E2, no change of S8.
- Exploratory error model (no flight; `analysis/diag_next/what_to_add_model.py/.txt`), median distance to a 10 m error: E2 154 m; IMU five times better 254 m; downward Doppler radar 202-840 m (bias 5-1 %).
  Radar is excluded: it measures the ground velocity, so learning the wind is no longer needed, and radar-inertial odometry is published (Doer and Trommer 2020, 10.1109/MFI49285.2020.9235254).
- Proposed side tables, each waits for the user's word: (1) how long E2 must learn the wind before the loss (no data yet); (2) run `cdrag` (another true drag law, ready, 973 dev flights);
  (3) computing cost of the filter. Already available for the paper: advantage against tolerance (S8), unfamiliar sites (`XSITE.md`), 99 real flights (`RL.md`).

## 2026-12-26 - "Viết luật học gió": the test LEARN is written, not flown
- `analysis/staged/env/LEARN_criteria.md`; flyers `e2cm5_l060`, `_l120`, `_l300` (E2 v5 whose law sees only the last 60, 120, 300 s; one setting, no estimator file touched); evaluator `learn_eval.py`; tests.
- A sensitivity table for the paper on the S7 segments. E2 v5 stays closed with its 900 s window, whatever the result. The run waits for the user to name it.
- 2026-12-26: user "Bay đi" in answer to the request to fly it. Run 51962959828, 1800 flights, tests green on ce17a8c before the request.

## 2026-12-26 - "thêm cái gì bên ngoài vào mà vẫn giữ hướng bài": the direction of the paper, not a device (user corrected my first reading)
- Exploratory one-axis model, no flight (`analysis/diag_next/external_addon_model.py`, `.txt`): learned law / constant law at equal safety, +-10 m: 1.19 as it is, 1.06 with an IMU x5 better, 1.19 with an airspeed sensor, 1.00 with any ground-speed sensor. A ground-speed sensor makes the paper's idea useless.
- Extensions that keep the direction, offered, none chosen: (1) a flown turn-back (C1 of PLAN_v5 names it; never flown, Q10); (2) intermittent GNSS, the drone learns again at each return (model: one position fix needed every 70 m against 62 m with the constant law at +-10 m, 132 against 114 m at +-25 m, late requests 3-5 %); (3) the distance formula as an explanation only (S7: flown / predicted 1.02 and 1.04), the test PREDICT stays parked.
- S8 is used up: a main result on (1) or (2) would need the unopened wind days and new rules.
- Same day, user: "giữ hướng làm ko phải giữu hướng thuật toán": the PROBLEM stays (GNSS lost, no camera, wind, how far is safe); the algorithm may change. This reopens the ground-speed radar set aside above: it is an onboard sensor and no camera.
  - Changing only the algorithm has no room: E2 told everything at the loss reaches 148 m against 156 m (C0e). New information is needed.
  - Published radar-inertial odometry: final error below 0.6 % of the distance on tracks over 200 m (Doer and Trommer 2020, abstract, 10.1109/MFI49285.2020.9235254). Radar alone is therefore no contribution.
  - Exploratory (`analysis/diag_next/radar_dropout_model.py`, `.txt`): radar all the time 699 m at +-10 m (E2 now 104) and the wind law no longer matters (1.01). Radar with gaps: the learned law bridges gaps the constant law cannot, 1.37 (30 s gaps, +-10 m) and 1.76 (50 s gaps, +-25 m); shorter gaps 1.00-1.01, longer gaps as without radar.
  - HYPOTHESIS only: one-axis model, gap patterns invented. Open before any design: is radar + in-flight wind law published, and how long are real radar gaps? Offered to the user, not started. S8 and E2 v5 unchanged.
- Same day, user: "thêm 1 cái gì đó bên ngoài chưa ai làm có thể gắn trên drone". Exploratory, no flight, quick searches only:
  - **Dropped beacons** (the drone carries small radio beacons and drops them itself after the loss, `analysis/diag_next/dropped_beacon_model.py`, `.txt`): mean safe distance 106 -> 129 m at +-10 m, 198 -> 259 m at +-25 m (8 beacons, 100 m reach); with 50 m reach the learned law keeps its lead (1.20 / 1.21). All beacon numbers are my assumptions. **Already published in part** (abstracts read): arXiv 2110.08853 (2021) places new UWB anchors while exploring and keeps the position uncertainty under the user's threshold, with simulations and experiments on INDOOR DRONES; arXiv 2101.09750 plans landmarks that a vehicle deploys in tunnels. What was not found: outdoors in wind, with the wind learned in flight deciding when to drop the next one. Quick search, not a proof.
  - Thread or fibre paid out behind the drone (ground speed along the track only, `along_track_model.py`, `.txt`): 104 -> 110-112 m at +-10 m, 186 -> 217-227 m at +-25 m; the cross-track drift stays. Not found published for navigation; too little gain.
  - Two laser rangefinders fore and aft: published for aircraft (dual airborne laser scanners, Ohio University). Radar: published.
- Nothing chosen. S8, E2 v5 and the present paper unchanged.

## 2026-12-26 - "Viết luật bay thật": the test RF is written, nothing run
- `analysis/staged/env/RF_criteria.md`, evaluator `experiments/ml/rf_eval.py`, tests. Whole E2 v5 and the S8 rivals replayed on public PX4 logs (CC-BY) with GNSS hidden for 60 s; judged at 40 s; secondary evidence, reported whatever comes out.
- The NOT ENOUGH verdicts of RP and RP2 stand (80 vehicles per board family). This is a smaller question, asked after the counts and before any filter output on these logs. The 37 vehicles found so far (15 in the test half) are too few; the rest of both pools has to be opened first (stage 0).
- It cannot show that learning the wind lowers the drift (power 0.24 at 30 vehicles). Stages 0, A, B each wait for the user.
- User, same day: "Đếm log bay thật" (stage 0), then on the risks of RF: "t ko quan tâm, m phải xử lý hết cho t, nhiệm vụ của m". Read as: the whole test RF is mine to carry out, stages 0, A and B, by the committed rules and without asking between them.
  It covers RF only: no change to E2 v5, the scales, S8 or the thresholds, and the limits of RF_criteria.md Section 7 are still written into the paper.

## 2026-12-26 - RF stage 0: STOP
- 1866 logs opened, 33 dev and 20 test vehicles; the rule asks for 30 test vehicles (`RF_count.md`). Not loosened. Stages A and B do not start; the handover of the same day covered them only "if the stage before them allows it".
- Stage A tools were written and tried on five dev logs before the count was complete; stated in the report. Open question to the user: a larger pool (other autopilot boards), as an amendment made before any filter sees a test log.
- User, same day: "Mở rộng kho log". RF gets a larger pool (`RF_criteria.md` Section 9: other boards, vehicles with one log), all opened, thresholds unchanged, last extension. Dev seed 92105 registered for drawing these logs.
- LEARN judged: 60 / 120 / 300 s all ENOUGH at +-10 m (28 / 24 / 14 of 600 lost); at +-25 m only 300 s. Side table with the advice 300 s; E2 unchanged (`LEARN.md`).

## 2026-12-27 - "Thêm hai luật rồi mở": RF gets rule R8 and the side result F4, then the test half is opened
- After the dev table A3 the user was told: E2 better than IAE, VB, PX4, Crocoll, level with the constant law, own bound too small; 46 % risk of no result on the test half. Asked for two amendments before the one-shot test; answer: "Thêm hai luật rồi mở".
- `RF_criteria.md` Section 14: compass rule R8 (20 deg, from the log alone, before the cut; numbers without it always printed), safety scales chosen on dev as at S7 and judged once on test (side result). F1-F3, thresholds and the reading do not change.
- Read as: approval to write both, fly A3 once more, freeze and open the test half once, then report and STOP. E2 v5, S8 and its scales stay closed.

## 2026-12-27 - Place of the real-flight test in the paper (written while run 52071436754 is still flying the test half; no test number has been seen by anyone)
- User: "Nếu chạy trên log bay thật thì phải lấy đây là cái chính là thì nó mới uy tín hơn" (the real logs should be the main result, that is more credible).
- Director's proposal, not yet answered: **two main results, each for its own claim.** RF (recorded real flights, GNSS hidden, `RF_criteria.md`): drift and own error bound on real sensors. S8 (closed loop, measured wind): how far the drone flies safely, which a replay cannot show, since the recorded drone does not obey the filter.
- Holds whichever way the user decides and whatever comes out: the RF reading of Section 6 stands in the abstract and in the results, not in an appendix. No criterion, threshold or scale changes.

## 2026-12-27 - RF closed: NOT CONFIRMED (own bound too small)
- Test half flown and judged once (run 52071436754, `RF.md`). E2 drifts less than IAE, VB, PX4 and Crocoll on 115 real drones; own bound 78 % where 80 % was needed; learning the wind gave no gain (constant law 0.94, WORSE). Goes into the abstract and the results as it is.
- E2 v5, S8, scales and the RF test half stay closed. A better bound or another use of the learned law would be a new version with new data.

## 2026-12-29 — User: the new part does not win on real recordings, so the paper does not stand as it is
- Words: "quan trong la phan moi cua t lai ko thang thi no cha giai quyet dc van de gi ... hoan toan ko on". Agreed: learning the wind is not to be the headline.
- Tried at once on the development half: learning the drone's own gyro errors before the loss; about 13 % less tilt error, no new headline (`analysis/diag_rf/CAUSE.md` item 6).
- Proposed, not decided: same problem, other contribution: how far a drone can go without GNSS and camera, what limits it and whether self-reported errors can be trusted, on recorded flights of real drones and measured wind; E2 is the strongest method in it. First step: check whether somebody has published this.

## 2026-12-29 — User: "Kiểm bay thẳng đều"
- One test decides whether learning the wind stays a contribution on real flights: straight and steady flight after the loss (`analysis/staged/env/SS_criteria.md`). Stage D on unseen stretches of the dev logs can end it; stage T on vehicles no filter has seen judges it once. E2 is not changed.

## 2026-12-29 - SS stage D: STOP. Learning the wind is no longer a main contribution
- Constant law / E2 at 40 s 0.983 [0.872, 1.090], 86 outages, 36 vehicles, 1.05 needed (`analysis/staged/env/SS.md`). By the rule written before the run: no stage T, no new log to a filter, no further search for a kind of flight in which it wins. It stays in the paper as a gain in simulation that real recordings did not show.
- Same question from the user that day, "co nen doi huong sang theo kieu them cam bien do van toc hay bi ngat quang ko": advised no; a gap of such a sensor is the same situation, and SS says learning does not pay in it on real recordings.
- Open for the user: the new main claim (how far, what limits it, can the self-report be trusted).

## 2026-12-30 - REH: rehearsed outages set the stop (user: "Chạy tập mất GPS")
- The user judged the paper not strong enough; the proposal: while GNSS is there, a copy of the filter practises outages, and the drone sets its stop from them. Stage 1 on the development half only, rules `staged/env/REH_criteria.md` written first. GO needs +15 % safe time for E2 at +-10 m at equal safety; otherwise it is dropped as a main contribution.
- Filters, frozen RF code and the RF test half stay untouched.
- Run 52752362097 ended (42/42). Check C1 FAIL: millimetre differences between processor types, stop and exit times identical; nothing judged, G not seen (`staged/env/REH.md`). Open for the user: C1 with exact equality for what is judged and 0.05 m for the position error, then judge the same table once.
- User: "Sửa C1 rồi chấm". C1 amended (`REH_criteria.md` Section 9), the same table judged once: G = 1.076 [1.019, 1.152], 1.15 needed: **STOP**. Rehearsals are no main contribution; no stage 2, no new log. By the rule written before the run the next step is the paper with what there is; its main claim is the user's to fix.
