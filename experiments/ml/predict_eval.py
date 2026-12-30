"""Predict first, accept or refuse the mission, then fly (analysis/staged/env/PREDICT_criteria.md). Nothing here reads a truth except `judge`, after the predictions are locked.

  python3 predict_eval.py freeze --features s7v5d_features.csv --segments data/s7/s7_segments.csv --out PREDICT_frozen.json     (S7 only)
  python3 predict_eval.py lock   --law law.csv --frozen PREDICT_frozen.json --out locked.csv        (stage A: the wind law at the final entry, no outage flown)
  python3 predict_eval.py judge  --features pf_features.csv --wstd pf_wstd.csv --segments pf_segments.csv --flights pf_flights.csv --locked locked.csv --frozen PREDICT_frozen.json
                                 --calib S7_calib_v5d.json --rivals S7_rivals.json                  (stage B)
"""
import argparse, json, os, sys
import numpy as np
import pandas as pd
from scipy.stats import betabinom
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import s78_eval as E  # noqa: E402
import s8_rivals as V  # noqa: E402

OURS, SPEED = 'e2cm5', 5.0                          # SOURCE: S8 (S78_criteria.md): the frozen flyer and the mission speed [m/s]
IAE, VB, PX4, CONST = ('iaer1005', 'iaer1005_q10'), ('vb5', 'vb5_q05'), ('e0p_def', 'e0p_def_cm', 'e0p_def_hd'), ('e0cm5', 'e0cm5_pool')
RIVALS = IAE + VB + PX4
FL = (OURS,) + RIVALS + CONST
SEEDS, PLACES, N_PLACE = (97001, 97360), ('hartheim', 'isabel', 'fino1'), 120
LAW = ['law_sig', 'law_T', 'law_q']
QA, SL, SA = 0.0095, 0.40, 0.1                      # RANGE: drift of the specific force [m/s^2/sqrt(s)] (x0.5 / x2 -> 0.85 / 1.21 on S7), SOURCE: linear drag slope [1/s] and drag noise [m/s^2] of analysis/diag_next/range_formula.py
R95 = np.sqrt(-2*np.log(0.05))                      # radius of the 95 % circle of a round 2D Gaussian, in units of one axis' standard deviation
CG = np.round(np.arange(0.5, 3.01, 0.1), 1)         # CHECK: grid of the gauge's one safety factor
A_LOST = 17                                         # SOURCE: S7_calib_v5d.json, lost flights allowed on the 600 S7 segments (as every own-bound scale)
BAND = (0.80, 1.25)                                 # CHECK: F1, median flown / predicted
MISSIONS = {20: (50, 75, 100, 125, 150), 50: (50, 100, 150, 200, 300)}
FORMAT = 'predict-v1'


def growth(law, T=400.0, dt=0.05):
    """One-axis filter covariance, GNSS for 80 s and then none -> times [s] and the standard deviation of ONE axis' position error (nt x n)."""
    sg, Tg, q = np.asarray(law, float).T
    sg, n = np.maximum(sg, .05), len(sg)
    ag = np.exp(-dt/np.maximum(Tg, .05))
    F = np.repeat(np.eye(6)[None], n, 0)            # position, velocity, tilt error, acceleration bias, mean wind, gust
    F[:, 0, 1] = F[:, 1, 2] = F[:, 1, 3] = dt
    F[:, 5, 5] = ag
    Q = np.zeros((n, 6, 6))
    for i, v in enumerate((0, .0005**2*dt, QA**2*dt, 1e-8*dt, np.maximum(q, 1e-3)**2*dt, sg**2*(1 - ag**2))):
        Q[:, i, i] = v
    P = np.zeros((n, 6, 6))
    P[:, range(6), range(6)] = np.c_[np.ones(n), np.full(n, .25), np.full(n, .01), np.full(n, .04), np.full(n, 400.), sg**2]
    Ha, eye, k0, out = np.array([0, SL, 0, 1., SL, SL]), np.eye(6), int(round(80/dt)), []

    def upd(P, H, r):
        PH = P@H
        return P - PH[:, :, None]*PH[:, None, :]/(PH@H + r)[:, None, None]
    for k in range(k0 + int(round(T/dt))):
        P = upd(F@P@F.transpose(0, 2, 1) + Q, Ha, SA**2)
        if k < k0 and k % 4 == 0:
            P = upd(upd(P, eye[0], .25), eye[1], .0025)
        if k >= k0 and (k - k0) % 5 == 4:
            out.append(np.sqrt(P[:, 0, 0]))
    out = np.array(out)
    return (np.arange(len(out)) + 1)*5*dt, out


def reach(t, g, level, v=SPEED):
    """Distance at which g first exceeds level; the end of the table if never."""
    h = g > level
    return np.where(h.any(0), t[h.argmax(0)], t[-1])*v


def predict(law, c):
    """-> {W: (P point prediction, D safe distance)}: P where the rms horizontal error reaches the tolerance, D where c times the 95 % circle does.
    No law (the drone never reached the final entry): NaN, the mission is refused and the flight counts as lost."""
    law = np.asarray(law, float)
    ok, out = np.isfinite(law).all(1), {W: (np.full(len(law), np.nan), np.full(len(law), np.nan)) for W in E.WV}
    t, g = growth(law[ok])
    for W, (P, D) in out.items():
        P[ok], D[ok] = reach(t, g*np.sqrt(2), W/2), reach(t, g*R95*c[W], W/2)
    return out


def flown(df, seg, W, f=OURS):
    return df[df.flyer == f].set_index('seed').reindex(seg.seed.to_numpy())[f'L{W}'].fillna(0).to_numpy(float)


def safe(L, D):
    lost = ~(L > D) | ~(D > 0)                      # no prediction = lost
    return np.where(lost, 0.0, D), lost


def freeze(df, seg):
    E.check_seeds(seg, (94001, 94600), 'freeze')
    law = df[df.flyer == OURS].set_index('seed').reindex(seg.seed.to_numpy())[LAW].to_numpy(float)
    out = dict(format=FORMAT, n=len(seg), a=A_LOST, QA=QA, SL=SL, SA=SA, speed=SPEED, c={}, one_number={}, lost={})
    ok, D = np.isfinite(law).all(1), np.full(len(law), np.nan)
    t, g = growth(law[ok])
    for W in E.WV:
        L = flown(df, seg, W)
        cnt = []
        for c in CG:
            D[ok] = reach(t, g*R95*c, W/2)
            cnt.append(int(safe(L, D)[1].sum()))
        i = next(i for i, x in enumerate(cnt) if x <= A_LOST)
        out['c'][f'W{W}'], out['lost'][f'W{W}'], out['one_number'][f'W{W}'] = float(CG[i]), cnt[i], float(np.median(L))
    return out


def lock(law, fz):
    if (fz['format'], fz['QA'], fz['SL'], fz['SA'], fz['speed']) != (FORMAT, QA, SL, SA, SPEED):
        raise ValueError('frozen file of another version')
    o = law[['seed'] + LAW].sort_values('seed').reset_index(drop=True)
    for W, (P, D) in predict(o[LAW], {W: fz['c'][f'W{W}'] for W in E.WV}).items():
        o[f'P{W}'], o[f'D{W}'] = P, D
    return o


def limit(n, cal):
    """Largest lost count of n new flights that a gauge calibrated on S7 exceeds with 5 % chance (P2 of S8, the same margin and day clustering)."""
    mg = E.margin(600, cal['deff'])
    m = int(round(n/cal['deff']))
    return int(betabinom.ppf(.95, m, mg['n_eff'] - mg['k_eff'] + 1, mg['k_eff'])/m*n)


def diff_boot(x, codes, reps=2000, seed=20261224):
    """Mean of x with a day-block bootstrap, 90 % interval."""
    gn, gd = np.bincount(codes, weights=x), np.bincount(codes)
    ix = np.random.default_rng(seed).integers(0, len(gd), (reps, len(gd)))
    b = gn[ix].sum(1)/gd[ix].sum(1)
    return float(x.mean()), float(np.percentile(b, 5)), float(np.percentile(b, 95))


def verdict(r):
    if not (r['F1'] and r['F2'] and r['S1']):
        return 'DROPPED'
    if not (r['S2'] and r['S2b']) or r['S3'] == 'WORSE':
        return 'PARAGRAPH'
    return 'HEADLINE' if r['S3'] == 'BEATEN' else 'SECOND CONTRIBUTION'


def judge(df, ws, seg, fl, locked, fz, cal, riv, out=print):
    place = seg.source.astype(str).str.split('_').str[0].to_numpy()
    ok = sorted(seg.seed) == list(range(SEEDS[0], SEEDS[1] + 1)) and all((place == p).sum() == N_PLACE for p in PLACES)
    ok &= all(sorted(fl[fl.flyer == f].seed) == sorted(seg.seed) for f in FL) and len(locked) == len(seg) and cal.get('version') == 'v5d' and riv.get('format') == V.FORMAT
    if not ok:
        raise ValueError('T0: segments, places, flyers or frozen files are not the registered ones; no number is printed')
    lk = locked.set_index('seed').loc[seg.seed.to_numpy()]
    lw = df[df.flyer == OURS].set_index('seed').reindex(seg.seed.to_numpy())[LAW].to_numpy(float)
    if not np.allclose(lw, lk[LAW].to_numpy(float), rtol=1e-6, atol=1e-9, equal_nan=True):
        raise ValueError('T1: the wind law of the full flight is not the locked one; no number is printed')
    again = lock(locked, fz).set_index('seed').loc[seg.seed.to_numpy()]
    if not np.allclose(again.to_numpy(float), lk[again.columns].to_numpy(float), rtol=1e-6, equal_nan=True):
        raise ValueError('T2: the locked predictions do not follow from the locked law; no number is printed')
    codes, F, R = E.day_codes(seg), {f: E.FlyerData(df, seg, f) for f in FL}, {}
    for W in E.WV:
        L, P, D = flown(df, seg, W), lk[f'P{W}'].to_numpy(float), lk[f'D{W}'].to_numpy(float)
        r = R[W] = {}
        en = (L > 0) & np.isfinite(P)               # F1 and F2 compare distances, so they need an entry; S1-S3 count the others as lost
        med = {p: float(np.median((L/P)[en & (place == p)])) for p in PLACES}
        med['all'] = float(np.median((L/P)[en]))
        r['F1'] = all(BAND[0] <= x <= BAND[1] for x in med.values())
        eP, e1 = np.abs(np.log(L[en]/P[en])), np.abs(np.log(L[en]/fz['one_number'][f'W{W}']))
        d = diff_boot(eP - e1, np.unique(codes[en], return_inverse=True)[1])
        r['F2'] = d[2] < 0
        S, lost = safe(L, D)
        lp = {p: int(lost[place == p].sum()) for p in PLACES}
        r['S1'] = int(lost.sum()) <= limit(len(seg), cal) and max(lp.values()) <= limit(N_PLACE, cal)
        out(f'\n===== +-{W//2} m =====')
        out(f'{int((~en).sum())} flights of E2 without a final entry (lost). F1 median flown / predicted: ' + ', '.join(f'{k} {v:.2f}' for k, v in med.items()) + f' -> {"MET" if r["F1"] else "NOT MET"}')
        out(f'F2 mean |log error|: formula {eP.mean():.3f}, one number for all {e1.mean():.3f}, difference {d[0]:+.3f} [{d[1]:+.3f}, {d[2]:+.3f}] -> {"MET" if r["F2"] else "NOT MET"}')
        out(f'S1 gauge lost {int(lost.sum())} of {len(seg)} (limit {limit(len(seg), cal)}), per place {lp} (limit {limit(N_PLACE, cal)}) -> {"MET" if r["S1"] else "NOT MET"}')
        tab = {'E2 + gauge': (np.nan_to_num(D), L)}
        for key, group in (('S2', RIVALS), ('S2b', CONST)):
            r[key] = True
            for f in group:
                Sr, lr = E.S_at(F[f], W, cal['flyers'][f][f'W{W}']['idx'])
                q = E.day_boot(S, Sr, codes)
                r[key] &= q[1] > 1
                tab[f] = (np.nan_to_num(F[f].DS[W][:, cal['flyers'][f][f'W{W}']['idx']]), flown(df, seg, W, f))
                out(f'{key} E2 + gauge / {f:13s} {q[0]:.3f} [{q[1]:.3f}, {q[2]:.3f}] {"farther" if q[1] > 1 else "not shown"}; mean safe distance {S.mean():.1f} / {Sr.mean():.1f} m; it lost {int(lr.sum())}')
            out(f'{key} -> {"MET" if r[key] else "NOT MET"}')
        z = riv['rules'][f'W{W}'][f'{OURS}:wstd']
        s = ws[ws.flyer == OURS].set_index('seed').s60.reindex(seg.seed.to_numpy()).to_numpy(float)
        Sw, lw_ = V.score('wstd', L, s, z['k'], z['p'])
        q = E.day_boot(S, Sw, codes)
        wp = {p: int(lw_[place == p].sum()) for p in PLACES}
        w_ok = int(lw_.sum()) <= limit(len(seg), cal) and max(wp.values()) <= limit(N_PLACE, cal)
        r['S3'] = 'BEATEN' if r['S1'] and (not w_ok or q[1] > 1) else 'WORSE' if w_ok and q[2] < 1 else 'LEVEL'
        tab['E2 + wind std'] = (V.stop_at('wstd', s, z['k'], z['p']), L)
        out(f'S3 gauge / simple rule (60 s wind std, same filter) {q[0]:.3f} [{q[1]:.3f}, {q[2]:.3f}]; the simple rule lost {int(lw_.sum())}, per place {wp} -> {r["S3"]}')
        out('missions of a fixed length, accepted / completed / lost [% of all]:')
        for n, (d_, l_) in tab.items():
            out(f'  {n:14s} ' + ' | '.join(f'{m} m {100*(d_ >= m).mean():3.0f} {100*((d_ >= m) & (l_ >= m)).mean():3.0f} {100*((d_ >= m) & (l_ < m)).mean():3.0f}' for m in MISSIONS[W]))
        for p in PLACES:
            out(f'  {p}: E2 + gauge mean safe {S[place == p].mean():.0f} m; ' + ', '.join(f'{f} {E.S_at(F[f], W, cal["flyers"][f][f"W{W}"]["idx"])[0][place == p].mean():.0f}' for f in RIVALS + CONST) + f'; simple rule {Sw[place == p].mean():.0f}')
        r['verdict'] = verdict(r)
        out(f'VERDICT +-{W//2} m: {r["verdict"]}' + ('' if W == 20 else ' (not the judged width)'))
    return R


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('cmd', choices=('freeze', 'lock', 'judge'))
    for a in ('features', 'wstd', 'segments', 'flights', 'law', 'locked', 'frozen', 'calib', 'rivals', 'out'):
        ap.add_argument('--' + a)
    o = ap.parse_args(argv)

    def js(p):
        with open(p) as h:
            return json.load(h)
    if o.cmd == 'freeze':
        with open(o.out, 'w') as h:
            json.dump(freeze(E.load_features([o.features]), E.load_segments(o.segments)), h, indent=1)
    elif o.cmd == 'lock':
        lock(pd.read_csv(o.law), js(o.frozen)).to_csv(o.out, index=False)
    else:
        judge(E.load_features([o.features]), pd.read_csv(o.wstd), E.load_segments(o.segments), pd.read_csv(o.flights), pd.read_csv(o.locked), js(o.frozen), js(o.calib), js(o.rivals))


if __name__ == '__main__':
    main()
