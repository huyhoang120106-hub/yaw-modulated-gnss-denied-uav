# Stage B1-diag criteria: why does the linear filter's gain fail in B1b (light) and B1e (W 50)?

Committed before any diagnostic code or run (user, 2026-11-02: "xử lý lỗi sai trước là do
đâu"). B1 stays FAIL; nothing here changes B1's verdict or thresholds. Dev seeds only.

## Post-hoc observations that motivate the hypotheses (exploratory, from the B1 files)

- The gain depends on airspeed: Spearman(log r, airspeed) 0.24–0.72 in the quadratic-truth
  cells (median r 1.03–1.42 in the low-airspeed half, 1.32–2.26 in the high half); ≈ 0 under
  the linear-drag truth (B1b), whose high-airspeed gain drops to 1.06–1.26.
- Low airspeed is not a physical limit: there the A1b bound is *longer* (light 160 / 405 m,
  moderate 110 / 265 m at W 20 / 50), yet the linear filter reaches only 0.41–0.85 of it
  (0.57–1.08 at high airspeed).
- The gain does not correlate with t_loss (Spearman −0.14…0.27).

## Hypotheses

- **H1 nonlinearity.** The filter linearises the quadratic drag once (one operating point) and
  has no model-error noise. At low airspeed gusts are a large fraction of |v_a|, so the
  second-order drag term (≈ D2 σ² / m) is read as wind / velocity information.
- **H2 stale operating point.** The point is set at t_s = 60 s from E0's wind and held to
  t_loss (125–584 s) and beyond.
- **H3 drag law (B1b only).** With the truth linear, the quadratic model's slope 2 D2 |v_a|
  differs from the truth's D1 (×2.6 at 10 m/s), so the information it takes from the drag is
  wrong in proportion.

## Interventions (the linear filter only; E0 runs of B1 reused as the baseline)

| id | change | tests | candidate fix? |
|---|---|---|---|
| **V1 `nl`** | each 50 Hz block the drag is evaluated at the filter's *current* airspeed estimate (nonlinear prediction in the velocity propagation and the accelerometer innovation, Jacobian at the current estimate); the nominal (Φ, Q_d, f0, gust frame) is refreshed about the filter's own mean-wind estimate every 1 s | H1 + H2 | yes |
| **V2 `loss`** | one refresh about the filter's own mean-wind estimate at the first block after t_loss | H2 | yes |
| **V3 `law`** | the filter uses the truth's linear law D1 instead of E0's quadratic model | H3 | **no** (oracle: uses the truth law; diagnostic only) |

No intervention reads truth except V3 (marked oracle).

## Runs (dev seeds 92101–92125, S0, v = 5 m/s, W ∈ {20, 50} m, in the loop, E0's drag model)

V1 on B1a light, B1a moderate, B1b light, B1e moderate; V2 on B1a light; V3 on B1b light.
150 runs.

## Rules (per intervention X vs the B1 linear filter L0 on the same seeds and cell)

Paired Wilcoxon signed-rank on log(L_X / L_L0) (floor 5 m), HL ratio + 95 % CI, per W.
"X helps in a cell" = HL ≥ 1.10 and p < 0.05 at **both** W.

- H1 supported: V1 helps in B1a light **and** B1e moderate (and helps more in the
  low-airspeed half: reported, not gating).
- H2 supported: V2 helps in B1a light.
- H3 supported: V3 helps in B1b light.

Reported for every run set: X vs E0 (r as B1), low / high airspeed halves, fraction of B_E0
(B1a cells, A1b bound per seed).

## After the diagnosis

A supported non-oracle intervention becomes the candidate. It is judged only in a new stage
**B1f** on unused dev seeds 92151–92200 (B1a 50 seeds; B1b–e 92151–92175), with E0 flown on
the same seeds and B1's cells and thresholds unchanged (median r ≥ 1.10 and p < 0.05 in every
cell × W). B1f criteria are committed before its runs. If no hypothesis is supported: report
and stop; claim 3 is then stated only where B1 held.
