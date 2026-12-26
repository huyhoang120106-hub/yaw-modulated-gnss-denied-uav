"""Stage B2a fits and rules D1-D5 (analysis/staged/B2a_criteria.md).
Usage: python3 b2a_fit.py <screen dir>  -> prints the report numbers, writes <dir>/_fit.json
Uses only the screened list frozen in <dir>/_state.json (vehicles with >= 2 eligible logs).
"""
import json
import math
import os
import sys

import numpy as np

from b2a_lib import fit, holdout, lq_covariance, quat_to_R, drag_at, N_WIN_MIN

GAIN_MIN = 0.05     # CHECK: D1 / D2 median gain (criteria)
FRAC_MIN = 0.60     # CHECK: share of vehicles with gain > 0 (criteria)
ALPHA = 0.05        # CHECK: criteria
RSE_MAX = 0.5       # CHECK: D3 relative standard error (criteria)
CORR_MAX = 0.95     # CHECK: D3 |corr(k1, k2)| (criteria)
IDENT_FRAC = 0.5    # CHECK: D3 share of fit logs (criteria)
STAB_TOL = 0.25     # CHECK: D4 relative agreement (criteria)
STAB_FRAC = 0.5     # CHECK: D4 share of logs (criteria)
N_PAIR_MIN = 10     # CHECK: minimum vehicles with a pair (criteria)
V_TRANSFER = (5.0, 10.0)   # [m/s] D5 airspeeds (criteria)


def load_windows(path):
    z = np.load(path)
    n = len([k for k in z.files if k.startswith('f_')])
    W = []
    for i in range(n):
        q = z['q_%d' % i]
        W.append({'f': z['f_%d' % i], 'az': z['az_%d' % i], 'R': quat_to_R(q), 'v': z['v_%d' % i]})
    return W


def wilcoxon(d):
    """Two-sided signed-rank p (exact without ties / zeros, else normal with tie correction)."""
    d = np.asarray(d, float)
    d = d[d != 0]
    n = d.size
    if n == 0:
        return 1.0
    a = np.abs(d)
    order = np.argsort(a)
    ranks = np.empty(n)
    sa = a[order]
    i = 0
    while i < n:
        j = i
        while j + 1 < n and sa[j + 1] == sa[i]:
            j += 1
        ranks[order[i:j + 1]] = (i + j)/2 + 1
        i = j + 1
    wp = ranks[d > 0].sum()
    if len(np.unique(a)) == n:
        f = np.zeros(n*(n + 1)//2 + 1)
        f[0] = 1
        for k in range(1, n + 1):
            g = f.copy()
            g[k:] += f[:-k]
            f = g
        f /= f.sum()
        c = np.cumsum(f)
        w = int(round(wp))
        pl = c[w]
        pu = 1 - (c[w - 1] if w > 0 else 0)
        return min(1.0, 2*min(pl, pu))
    mu = n*(n + 1)/4
    _, t = np.unique(a, return_counts=True)
    sg = math.sqrt(n*(n + 1)*(2*n + 1)/24 - np.sum(t**3 - t)/48)
    return math.erfc(abs((wp - mu)/sg)/math.sqrt(2))


def rule(ratio_logs):
    """gain = 1 - ratio; returns (median gain, p, share with gain > 0, supported)."""
    lr = np.log(ratio_logs)
    g = 1 - np.asarray(ratio_logs)
    p = wilcoxon(lr)
    med = float(np.median(g))
    frac = float(np.mean(g > 0))
    return med, p, frac, bool(med >= GAIN_MIN and p < ALPHA and frac >= FRAC_MIN)


def main(d):
    st = json.load(open(os.path.join(d, '_state.json')))
    pairs = []
    for u in st['vehicles_with_pair']:
        L = [json.load(open(os.path.join(d, f))) for f in sorted(os.listdir(d))
             if f.endswith('.json') and not f.startswith('_')]
        L = [r for r in L if r.get('vehicle_uuid') == u and r.get('n_eligible', 0) >= N_WIN_MIN]
        L.sort(key=lambda r: (str(r.get('log_date')), r['log_id']))
        pairs.append((u, L[0], L[1]))
    out = {'n_pairs': len(pairs), 'vehicles': []}
    print('vehicles with a pair: %d' % len(pairs))
    for u, ra, rb in pairs:
        Wa = load_windows(os.path.join(d, ra['log_id'] + '.npz'))
        Wb = load_windows(os.path.join(d, rb['log_id'] + '.npz'))
        rec = {'uuid': u, 'airframe': ra.get('airframe_name'), 'A': ra['log_id'], 'B': rb['log_id'],
               'nA': len(Wa), 'nB': len(Wb), 'rmse': {}, 'k': {}}
        fits = {}
        for m in ('L', 'Q', 'LQ', 'LQT'):
            fa, rm = holdout(m, Wa, Wb)
            fits[m] = fa
            rec['rmse'][m] = rm
            rec['k'][m] = [list(map(float, fa['k'][0])), list(map(float, fa['k'][1]))]
        # D3 identifiability (LQ on log A)
        cv, wd = lq_covariance(fits['LQ'], Wa)
        rec['ident'] = [bool(c[0] < RSE_MAX and c[1] < RSE_MAX and abs(c[2]) < CORR_MAX) for c in cv]
        rec['ident_detail'] = [[float(x) for x in c] for c in cv]
        rec['wind_drag_corr'] = float(wd)
        # D4 regime stability (LQ on log A, windows split at the median window airspeed)
        fq = fits['LQ']
        va = []
        for w, wnd in zip(Wa, fq['winds']):
            vr = w['v'] - np.array([wnd[0], wnd[1], 0])
            va.append(float(np.median(np.linalg.norm(vr, axis=1))))
        vmed = float(np.median(va))
        lo = [w for w, s in zip(Wa, va) if s < vmed]
        hi = [w for w, s in zip(Wa, va) if s >= vmed]
        stab = None
        if len(lo) >= 2 and len(hi) >= 2:
            kl = fit('LQ', lo)['k']
            kh = fit('LQ', hi)['k']
            agree = []
            for i in range(2):
                dl, dh = drag_at(kl[i], 'LQ', vmed), drag_at(kh[i], 'LQ', vmed)
                agree.append(abs(dl - dh)/max((dl + dh)/2, 1e-9) <= STAB_TOL)
            stab = bool(all(agree))
        rec['stable'] = stab
        rec['v_med'] = vmed
        # D5 share of the linear term
        rec['lin_share'] = {str(V): [float(fq['k'][i][0]/max(fq['k'][i][0] + fq['k'][i][1]*V, 1e-12))
                                     for i in range(2)] for V in V_TRANSFER}
        out['vehicles'].append(rec)
        print('%s %-22s nA %d nB %d | RMSE L %.4f Q %.4f LQ %.4f LQT %.4f | ident %s | stable %s | lin share@5 %s'
              % (u[:10], str(rec['airframe'])[:22], len(Wa), len(Wb), rec['rmse']['L'], rec['rmse']['Q'],
                 rec['rmse']['LQ'], rec['rmse']['LQT'], rec['ident'], stab,
                 np.round(rec['lin_share']['5.0'], 2)), flush=True)
    V = out['vehicles']
    if len(V) < N_PAIR_MIN:
        print('\nINSUFFICIENT DATA: %d vehicles with a pair (< %d)' % (len(V), N_PAIR_MIN))
        out['verdict'] = 'insufficient data'
    else:
        rL = np.array([v['rmse']['L'] for v in V])
        rQ = np.array([v['rmse']['Q'] for v in V])
        rLQ = np.array([v['rmse']['LQ'] for v in V])
        rT = np.array([v['rmse']['LQT'] for v in V])
        d1 = rule(rLQ/np.minimum(rL, rQ))
        lq = np.log(rL/rQ)
        p_lq = wilcoxon(lq)
        if d1[3]:
            form = 'mixed supported'
        elif p_lq < ALPHA and np.median(lq) < 0:
            form = 'linear dominates'
        elif p_lq < ALPHA and np.median(lq) > 0:
            form = 'quadratic dominates'
        else:
            form = 'undecided'
        d2 = rule(rT/rLQ)
        ident = float(np.mean([all(v['ident']) for v in V]))
        if ident < IDENT_FRAC:
            form += ' -> reported as NOT IDENTIFIABLE from these logs (D3)'
        st_ = [v['stable'] for v in V if v['stable'] is not None]
        stab = float(np.mean(st_)) if st_ else float('nan')
        out.update({'D1': {'median_gain': d1[0], 'p': d1[1], 'frac': d1[2], 'mixed': d1[3],
                           'median_log_L_over_Q': float(np.median(lq)), 'p_L_vs_Q': p_lq, 'form': form},
                    'D2': {'median_gain': d2[0], 'p': d2[1], 'frac': d2[2], 'thrust_scaled': d2[3]},
                    'D3': {'identified_frac': ident, 'median_wind_drag_corr': float(np.median([v['wind_drag_corr'] for v in V]))},
                    'D4': {'stable_frac': stab, 'n': len(st_), 'regime_dependent': bool(stab < STAB_FRAC)}})
        print('\nD1 mixed vs best single: median gain %.3f, p %.3g, share %.2f -> %s' % (d1[0], d1[1], d1[2], d1[3]))
        print('   L vs Q: median log(RMSE_L/RMSE_Q) %.3f, p %.3g' % (np.median(lq), p_lq))
        print('   FORM: %s' % form)
        print('D2 LQT vs LQ: median gain %.3f, p %.3g, share %.2f -> thrust-scaled %s' % d2)
        print('D3 identified (both axes) %.2f of fit logs; median max|corr(wind, drag)| %.2f'
              % (ident, out['D3']['median_wind_drag_corr']))
        print('D4 stable %.2f of %d logs -> regime dependent %s' % (stab, len(st_), stab < STAB_FRAC))
        for V_ in V_TRANSFER:
            s = np.array([v['lin_share'][str(V_)] for v in V])
            print('D5 linear share at %.0f m/s: median x %.2f y %.2f, IQR x [%.2f, %.2f]'
                  % (V_, np.median(s[:, 0]), np.median(s[:, 1]), *np.percentile(s[:, 0], [25, 75])))
    json.dump(out, open(os.path.join(d, '_fit.json'), 'w'), indent=1)


if __name__ == '__main__':
    main(sys.argv[1])
