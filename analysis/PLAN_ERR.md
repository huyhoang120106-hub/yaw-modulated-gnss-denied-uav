> **Superseded on 2026-11-28 by `analysis/PLAN_v5.md` (the user: "bỏ hết plan đi, viết lại plan mới"). Kept as history only; it governs nothing.**

# PLAN_ERR (2026-11-03): back to ERR, scope found by measurement

Decision (user + advisor, 2026-11-03): return to the ERR direction of `PLAN.md` (Excite – Retrodict
– Return: alternating yaw excitation separates the body-frame accelerometer bias from the
earth-frame wind during a GNSS outage). Advisor: light wind and model-parameter uncertainty;
run many cases and let the conditions where it works define the scope; work on the mathematics
(cost function, network features); many ablations; improve what is weak. Dryden / von Kármán stay
in the paper as the turbulence axis (not removed). Bias drift after the loss must be in the tests,
otherwise ERR has nothing to correct. The user asked Claude to run it autonomously as a UAV
expert (fixes allowed, logged; criteria committed before runs; no threshold loosened; dev / test
discipline kept).

## Framing

Vehicle-level rotation modulation: the whole multirotor's yaw rotation modulates the body-fixed
accelerometer bias while the steady wind stays earth-fixed; rotor-drag aiding turns the difference
into information (analogous to rotation-modulated INS, without a turntable). Theory to add:
spectral separation — the bias appears at the sweep frequency, turbulence enters through the gust
spectrum there, giving a turbulence threshold σ_u* and a sweep-frequency design rule (von Kármán's
slower spectral roll-off predicts it is harder than Dryden).

## Stages (each with criteria committed before its runs, report in analysis/staged/err/)

| stage | content |
|---|---|
| **R0** | feasibility (2D): steady light wind, bias drift after loss, unknown t_loss; fixed yaw vs continuous sweeps |
| **E1** | operating envelope: Latin hypercube over wind (speed, direction, σ_u, Dryden / von Kármán, deterministic forms), drag law and magnitude, IMU drift, mass / thrust, pre-loss calibration quality, sweep design; global sensitivity; scope statement found on dev, confirmed on test |
| **E2** | ablations: no sweep, continuous vs event-triggered, hand vs optimised sweep, no retrodiction, Gaussian vs robust smoothing, drag model, learned drag residual (features), oracles |
| **E3** | improve the weak parts found by E2 (optimal excitation by a Fisher-information cost, robust retrodiction, learned residual only if drag-model error is the bottleneck) |
| **E4** | 6-DoF and measured light wind (B3 simulator, MoTUS / WFIP2 light days) |
| **E5** | frozen test run for the paper numbers |

The A/B-stage machinery (PCRB, 3D simulator, E0-3D, real wind data, B2a drag law) is reused.
