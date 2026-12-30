# ERR theory: a Fisher-information cost for the yaw sweep (2026-11-03)

This is the cost function the advisor asked for. It refines `theory_spectral.md`. The script is
`analysis/err_fisher_design.m`, computed before any E1 flight. The predictions below are
therefore stated before the data that tests them.

## Model and cost

The earth-frame horizontal specific force under rotor-drag aiding (2D, small tilt) is

  z(t) = R(ψ(t)) b + c + e(t).

- b is the body-frame accelerometer bias.
- c is a constant nuisance (steady wind × drag slope + the means of everything else). It is not
  identifiable from z and is removed with the DC term.
- e is stationary noise with one-sided PSD

  S_e(f) = σ_u² (k∥² φ_u(f) + k⊥² φ_v(f)) / 2 + S_n,

  where:
  - k∥ = 2 D2 V / m and k⊥ = D2 V / m are the CB quadratic-drag slopes at airspeed V;
  - φ_u, φ_v are the unit-variance Dryden / von Kármán spectra (`wind/turb_psd.m`);
  - S_n is the ICM-20689 white noise.

For a periodic yaw profile with Fourier coefficient matrices G_k of R(ψ(t)), the Whittle
information rate about b is

  i = J / T = 4 Σ_{k ≥ 1} Re(G_kᴴ G_k) / S_e(k / P).

The **cost** is λ_min(i). The bias standard deviation after T seconds is 1/√(i T).

Two consequences follow directly from the formula:

- the DC part of R(ψ) is wasted. A ±90° sweep has mean R ≠ 0 and keeps only 1 − (2/π)² = 0.59 of the
  information;
- under turbulence, information is bought by pushing the harmonics up the gust spectrum. The yaw
  rate matters more than the amplitude.

## Numbers (V = 5 m/s, L_MIL = 116 m at 20 m, CB D2, m = 7.91 kg; grid ±15–180° × 10–45°/s)

| wind | best on the grid | sA ±180° @30°/s | sB ±90° @45°/s | sB / sA | continuous rotation @45°/s |
|---|---|---|---|---|---|
| σ_u = 0 | ±180°, any rate | 1.00 | 0.59 | 0.59 | 1.00 |
| Dryden, σ_u 0.1–0.7 | **±180° @45°/s** | 0.45 | 0.97–0.99 | 2.2 | 1.01 |
| von Kármán, σ_u 0.1–0.7 | **±180° @45°/s** | 0.51 | 0.91 | 1.8 | 1.06–1.07 |

At equal σ_u, von Kármán leaves about 0.6 of the Dryden information. Its −5/3 tail puts more gust
power at the sweep harmonics.

A continuous rotation gains only 1–7 % over the alternating ±180° @45°/s sweep. The alternating
sweep cancels the gyro scale-factor heading error, which a continuous rotation accumulates. The
alternating sweep is therefore the design, called **sC = ±180° @45°/s**.

## Turbulence threshold σ_u*

σ_u* is where the bias std after T equals the drift bias |b|.
- Mean |tempco| is 0.375 mg/°C (uniform within the ICM bound 0.75 mg/°C).
- At these σ_u the information scales as 1/σ_u².
- T = 60 s is the time to identify before the drift error grows: an order-of-magnitude choice.

| | σ_u* at ΔT = 2 °C | σ_u* at ΔT = 5 °C |
|---|---|---|
| sA, Dryden / vK | 0.30 / 0.25 m/s | 0.76 / 0.62 m/s |
| sB, Dryden / vK | 0.45 / 0.34 m/s | 1.1 / 0.85 m/s |
| sC, Dryden / vK | 0.45 / 0.35 m/s | 1.1 / 0.88 m/s |

## Predictions (refining theory_spectral.md; tested in R0 / E1 / E3)

- **P2′.** sB beats sA under turbulence, with σ_u* about 1.5× higher (not the ≈ 3× of the crude
  spectral estimate). In steady wind sA is better (sB keeps 0.59 of the information). E1's P2
  test (σ_u ≥ 0.3) is in the turbulent regime.
- **P3′.** von Kármán lowers σ_u* by about 1.2–1.3× against Dryden.
- **P5 (new, for E3).** sC dominates sA and sB everywhere. The optimised sweep in E3 starts from
  sC and adds the constraints the cost leaves out: tilt and controller cost, heading-dependent
  magnetometer error, gyro scale factor.
- **Scope shape.** The sweep should help when σ_u ≲ σ_u*(ΔT), a region growing with the drift. E1-b
  should find a box on σ_u and ΔT, or on σ_u alone, if the drift range dominates.

The cost leaves out the drift's own time variation (a ramp, not a constant), slow wind changes
(ramps add low-frequency nuisance and penalise slow sweeps further), and the closed-loop filter. E1
measures them.
