# Stage P2: feasibility check before any code or flight (2026-11-01)

PLAN_v3 P2 as written: zone length L ~ U[200, 1500] m; turn back when the remaining budget
equals the return need; PASS(C) = S2 crossings > S1. Arithmetic from existing dev results,
no new flight:

- Path speed in the simulator: **V = 5 m/s** (DESIGN, WP-R / WP-S path, `wpr_params`).
- Escape time of E0-std (stage 5 dev, MoTUS, G1): **T_true median 15 s (W = 20 m), 26 s
  (W = 50 m)**; M0b inflation k = 1.00 / 1.15 (T_esc ~ 0.6–0.7 x T_true).
- Out-and-back: turn at about T_esc / 2, so the safe reach is about V T_esc / 2:
  **~25–65 m** at 5 m/s.
- Upper bound from the truth ablations at t_loss (stage 3, T3.4): wind, tilt + b_a removed
  together cut the 30 s error by at most ~50–60 %, i.e. O3 can at most about double T_esc:
  reach **~130 m**, still below L_min = 200 m.

**Consequence:** with these numbers no strategy (S1, S2, nor the oracle O3) crosses a zone of
200–1500 m; crossing counts would be ~0 everywhere, PASS(C) cannot be met and the
headroom O3 − S2 is ~0 by construction, whatever (C) does. Running P2 as written would
cost ~3 h of computing for a known answer.

Options (user / advisor decision, not taken here):
1. **Keep L, change the metric:** primary = paired gain in safe reach d_max (S2 vs S1,
   continuous, more power); crossings reported.
2. **Scale L to the escape scale**, e.g. L ~ U[V T_esc/4, 2 V T_esc] (~10–130 m at 5 m/s).
3. **Raise the path speed** to a sourced SK8 cruise speed (changes drag and observability;
   needs a source or a range).
