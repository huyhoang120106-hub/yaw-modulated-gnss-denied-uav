# Stage E3 criteria: estimate the drag scale during the sweep (E0-kd)

Committed before any E3 flight. A one-condition smoke run (`e3smoke`) checked only that the code
runs; it is not part of the evaluation. E3 follows `E1b.md`. There, the worst break was the
under-estimated drag (× 0.7), the only case where the sweep did significant harm. The second limit was the
turbulence threshold (0.10 m/s, about a third of the Fisher bound).

## Idea

- E0-std holds its drag scale k_d (states 22:23) as consider states, so it never learns them.
- At a fixed heading, k_d and the wind (and the bias) are confounded. A sweep changes the airspeed
  direction in the body frame, and CB's drag is anisotropic (D2 0.36 / 0.28). The sweep therefore
  makes k_d observable: excitation for the drag model as well as for the bias.
- **E0-kd** (`experiments/wpn/wpn_e0_kd.m`) is E0-std with k_d released at detection. Before t_det
  it is E0-std exactly. E0-std itself is unchanged (frozen 87b4e69).

## Cases and arms

The cases come from `e1b_cases`: base, sig10, sig20, um30 (filter drag × 0.7), up30 (× 1.3), sh08
(linear share 0.8), caloff. Seeds are 92101–92120, as E1b.

New flights:
- E0-kd × {fixed, sA} on the 7 cases: 280 flights;
- E0-kd × sC (±180° @45°/s, the Fisher optimum) on base, sig10, sig20: 60 flights.

The E0-std arms are the E1b files of the same seed and case: same truth, wind and noise. That makes
340 new flights. Set names are `e1_e3<case>_<policy>_<seed>`.

## Rules

Per seed, ratio of L* (floor 5 m), HL [95 % CI], Wilcoxon p, at W 20 and 50:

- **E3-1 repair**: in um30, up30 and sh08, r_kd = L*(kd, sA) / L*(kd, fixed). The case is
  **repaired** if the HL lower bound is > 1 at both W, i.e. the E1b "kept" rule now holds.
- **E3-2 no harm**: in base, L*(kd, sA) / L*(std, sA) is non-inferior if the HL lower bound is
  ≥ 0.90 at both W.
- **E3-3 headline**: per case, L*(kd, sA) / L*(std, fixed) with its HL and CI. This is ERR (E0-kd +
  sweep) against the status quo (E0-std, heading held). It is reported for every case and is the
  number the paper uses, after held-out confirmation.
- **E3-4 drag alone**: L*(kd, fixed) / L*(std, fixed) per case. The prediction is ≈ 1 (no
  excitation, so k_d stays unobservable). If it is > 1, the k_d gain does not need the sweep, and
  the paper must not credit the sweep for it.
- **E3-5 turbulence**: in sig10 and sig20 (and base), does r_kd for sA / sC keep the gain? sC vs sA
  under E0-kd: HL and p (P5 under E0-kd).

A FAIL is reported with a cause hypothesis only. Held-out confirmation (calibration seeds 94001–…)
of the winning configuration is the next stage, with its own criteria.
