# ERR theory draft: spectral separation of bias and wind under yaw modulation

Draft for the advisor (2026-11-03). To be made rigorous in E1/E3; predictions P1–P4 are tested in E1.

## Measurement in the earth frame

With body rotation R(ψ) and rotor-drag aiding, the horizontal accelerometer rotated to the earth
frame reads (2D, small tilt)

  z(t) = R(ψ(t)) y(t) = (A/m)(v − w̄ − w_g(t)) + R(ψ(t)) b + R(ψ) n,

A the drag slope, w̄ the steady (unknown) wind, w_g the turbulence, b the body-fixed accelerometer
bias. At fixed heading R b and −(A/m) w̄ are both constants: only their sum is observable (the
`PLAN.md` H1 statement). Under an alternating sweep with zero net rotation and zero mean of R over a
cycle (the C1 conditions), R(ψ) b moves to the sweep harmonics while w̄ stays at DC.

## Separation in frequency

Estimating b is then a detection of a known-shape signal R(ψ(t)) b at the sweep fundamental
f_s = rate / (4·amp) against the turbulence term (A/m) w_g, whose power there is (A/m)² Φ_w(f_s).
Over an observation time T the matched-filter SNR is of order

  SNR ≈ κ² |b|² T / [(A/m)² Φ_w(f_s) + S_n],

κ the modulation depth (fundamental of sin ψ(t): 0.85 for ±180°, 1.0 for ±90°), S_n the
accelerometer white-noise density. Setting SNR = 1 within the time the error takes to reach the
corridor gives the **turbulence threshold**

  σ_u* ∝ κ |b| √T / [(A/m) √φ(f_s)],  φ = Φ_w / σ_u²,

above which the sweep no longer separates bias from wind.

## Numbers at 20 m (MIL-F-8785C L_u = 116 m)

| airspeed | sweep | f_s | Dryden φ(f_s) | von Kármán φ(f_s) | κ |
|---|---|---|---|---|---|
| 5 m/s | ±180° at 30°/s (PLAN.md, P2) | 0.042 Hz | 2.45 s | 2.79 s | 0.85 |
| 5 m/s | ±90° at 45°/s | 0.125 Hz | 0.28 s | 0.45 s | 1.00 |
| 5 m/s | ±45° at 45°/s | 0.250 Hz | 0.07 s | 0.14 s | 0.60 |

(45°/s is the PX4 MPC_YAWRAUTO_MAX default.)

## Predictions to test (E1)

- **P1** The ERR gain falls with σ_u and vanishes near σ_u*; in steady wind (σ_u = 0) the gain is
  set by the bias drift after the loss (no drift, no gain).
- **P2** A faster, smaller sweep (±90° at 45°/s) raises σ_u* by ≈ √(κ²φ ratio) ≈ 3× over the
  PLAN.md sweep — consistent with the P2 failure of the slow sweep in gusty wind.
- **P3** At equal σ_u, von Kármán turbulence lowers σ_u* by 1.3–1.6× relative to Dryden (more
  power at f_s).
- **P4** Too small an amplitude loses modulation depth (±45°: κ = 0.60): an optimum exists, which the
  Fisher-information cost of E3 should find.
