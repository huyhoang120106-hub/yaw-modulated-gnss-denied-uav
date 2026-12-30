"""Rule H: the wind-only flyability test of a measured wind segment (analysis/staged/env/S7_data_criteria.md section 2, answer D1 = H).

Can SK8 hold position in this wind? Same constants for every flyer, source and split; no mission, no flight outcome.
fly_check(w, fs): w is 3 x n (north, east, down; m/s; the cleaned series) -> dict with
  mean_horizontal_wind  [m/s]  |mean of the horizontal wind vector over the segment|
  peak_thrust_N         [N]    max over the 1 s moving mean of |m g e_down + D2 |w| w|| (hover thrust that balances weight and drag)
  h1, h2 (bool), fly_ok = h1 and h2.
H1 steady / tilt limit: mean_horizontal_wind <= V45 = sqrt(m g tan(tilt) / D2).
H2 gust / full thrust: peak_thrust_N <= T_MAX = 4 x one rotor's thrust at 100 % throttle.
Limits (stated, not hidden): hover only (no manoeuvre acceleration, no wind shear); D2 isotropic at the largest CB entry.
Constants are written to JSON by export_fly_constants.m from the MATLAB parameter files; s7_build_check.py (D-1) compares.
"""
import math

import numpy as np

G = 9.80665                  # [m/s^2] SOURCE: config/params_default.m p.g (standard gravity)
M = 7.910                    # [kg] SOURCE: config/params_default.m p.uav.m (CB Table II)
D2 = 0.36                    # [N s^2/m^2] SOURCE: params_default p.drag.D2, largest of diag(0.36, 0.28, 0.35) (CB Sec. IV-B); CHECK: used on all axes
T_ROTOR = 5.372*G            # [N] SOURCE: p3_params.m tb.T(end): [TM] thrust at 100 % throttle, 5372 gf x g, per rotor
N_ROTOR = 4                  # [-] SOURCE: SK8 quadrotor (CB Table II)
TILT_MAX = math.pi/4         # [rad] SOURCE: p3_mission_params.m c.tilt_max, PX4 MPC_TILTMAX_AIR default 45 deg
K_R = 3.0                    # [1/s] SOURCE: p3_mission_params.m c.K_R (attitude gain)
WIN_S = 3.0/K_R              # [s] CHECK: 3 time constants of the attitude loop (1 / K_R); shorter gusts are filtered by the vehicle

V45 = math.sqrt(M*G*math.tan(TILT_MAX)/D2)      # [m/s] H1 limit, 14.68
T_MAX = N_ROTOR*T_ROTOR                         # [N] H2 limit, 210.7


def thrust_needed(v):
    """Thrust magnitude [N] that balances weight and quadratic drag in wind v (3 x k, NED; down positive: weight along +down,
    drag D2 |v| v along the wind). Hover, vehicle at rest."""
    v = np.asarray(v, float)
    f = D2*np.linalg.norm(v, axis=0)*v
    f[2] += M*G
    return np.linalg.norm(f, axis=0)


def moving_mean(w, n):
    """Valid-window moving mean of each row of w (3 x N) over n samples -> 3 x (N - n + 1)."""
    c = np.cumsum(np.concatenate([np.zeros((w.shape[0], 1)), w], axis=1), axis=1)
    return (c[:, n:] - c[:, :-n])/n


def fly_check(w, fs):
    w = np.asarray(w, float)
    n = max(int(round(WIN_S*fs)), 1)
    if w.ndim != 2 or w.shape[0] != 3 or w.shape[1] < n:
        raise ValueError('w must be 3 x N with N >= the %d-sample window' % n)
    mean_h = float(np.hypot(w[0].mean(), w[1].mean()))
    peak = float(thrust_needed(moving_mean(w, n)).max())
    h1, h2 = mean_h <= V45, peak <= T_MAX
    return {'mean_horizontal_wind': mean_h, 'peak_thrust_N': peak, 'h1': bool(h1), 'h2': bool(h2), 'fly_ok': bool(h1 and h2)}


def constants():
    """The numbers D-1 compares with the MATLAB export."""
    return {'g': G, 'm': M, 'D2': D2, 'T_rotor': T_ROTOR, 'n_rotor': N_ROTOR, 'tilt_max': TILT_MAX, 'K_R': K_R,
            'win_s': WIN_S, 'V45': V45, 'T_max': T_MAX}
