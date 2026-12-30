"""WQC: quality control of one measured 20 Hz wind segment (analysis/staged/env/WQC_criteria.md, bug L21).

qc_segment(w, fs) -> (clean, info): w is 3 x n (north, east, down; m/s). Steps, all settings fixed in WQC_criteria.md:
  1 stuck runs (>= STUCK_N identical consecutive samples in a component) flagged, all components at those times
    replaced by linear interpolation;
  2 Vickers & Mahrt (1997) despiking with the EddyPro defaults: window WIN_S s moved by half its length, outliers
    beyond the window mean +- K_SIG standard deviations (3.5 horizontal, 5.0 vertical), runs of at most MAX_RUN
    outliers are spikes, replaced by linear interpolation, up to N_PASS passes;
  3 rejection when the flagged fraction exceeds REJECT_FRAC.
info: stuck (fraction of times flagged), spike (fraction of times with a spike in any component), ok (bool), passes.
A component with zero variance (the MoTUS vertical, replaced by Dryden in the simulator) is left as is.
"""
import numpy as np

STUCK_N = 20          # CHECK: WQC_criteria.md rule 1
WIN_S = 300.0         # SOURCE: EddyPro / VM97 window, 1/6 of a 30 min averaging period
K_SIG = (3.5, 3.5, 5.0)   # SOURCE: EddyPro Table 6-1 (u, v 3.5 sd; w 5.0 sd)
MAX_RUN = 3           # SOURCE: EddyPro / VM97, up to 3 consecutive outliers form a spike
N_PASS = 20           # SOURCE: EddyPro, repeated up to twenty times
REJECT_FRAC = 0.01    # SOURCE: VM97 / EddyPro hard flag, 1 % of the samples


def _runs(mask):
    """Start and end (inclusive) of each run of True in a boolean vector."""
    m = np.r_[False, mask, False].astype(int)
    d = np.diff(m)
    return np.flatnonzero(d == 1), np.flatnonzero(d == -1) - 1


def _interp(x, bad):
    if bad.any() and (~bad).any():
        t = np.arange(x.size)
        x = x.copy()
        x[bad] = np.interp(t[bad], t[~bad], x[~bad])
    return x


def stuck_mask(x, n=STUCK_N):
    """Samples in runs of at least n identical consecutive values."""
    f = np.zeros(x.size, bool)
    if x.size == 0:
        return f
    b = np.flatnonzero(np.diff(x) != 0)
    st = np.r_[0, b + 1]
    en = np.r_[b, x.size - 1]
    for s, e in zip(st, en):
        if e - s + 1 >= n:
            f[s:e + 1] = True
    return f


def despike(x, fs, k, win_s=WIN_S, max_run=MAX_RUN, n_pass=N_PASS):
    """VM97 / EddyPro despiking of one component. Returns the cleaned series, the spike mask, the passes used."""
    x = np.asarray(x, float).copy()
    n = x.size
    L = int(round(win_s*fs))
    L = min(L, n)
    step = max(L//2, 1)
    starts = list(range(0, max(n - L, 0) + 1, step))
    if starts[-1] + L < n:
        starts.append(n - L)
    spikes = np.zeros(n, bool)
    used = 0
    for _ in range(n_pass):
        out = np.zeros(n, bool)
        for s in starts:
            seg = x[s:s + L]
            sd = seg.std()
            if sd > 0:
                out[s:s + L] |= np.abs(seg - seg.mean()) > k*sd
        st, en = _runs(out)
        new = np.zeros(n, bool)
        for a, b in zip(st, en):
            if b - a + 1 <= max_run:
                new[a:b + 1] = True
        if not new.any():
            break
        used += 1
        spikes |= new
        x = _interp(x, new)
    return x, spikes, used


def qc_segment(w, fs):
    w = np.asarray(w, float)
    n = w.shape[1]
    live = [j for j in range(3) if w[j].std() > 0]
    st = np.zeros(n, bool)
    for j in live:
        st |= stuck_mask(w[j])
    clean = w.copy()
    for j in live:
        clean[j] = _interp(clean[j], st)
    sp = np.zeros(n, bool)
    passes = 0
    for j in live:
        clean[j], m, u = despike(clean[j], fs, K_SIG[j])
        sp |= m
        passes = max(passes, u)
    frac = float((st | sp).mean())
    return clean, {'stuck': float(st.mean()), 'spike': float(sp.mean()), 'flag': frac, 'ok': frac <= REJECT_FRAC,
                   'passes': passes}
