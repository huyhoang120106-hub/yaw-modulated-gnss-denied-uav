"""Rehearsed outages set the stop: evaluator of REH_criteria.md, stage 1. Reads two tables, no log.
  python3 -I reh_eval.py --targets RF_dev_outages.csv.gz --rehearsals REH_rows.csv.gz
Exit code: 0 evaluated, 1 a check failed (nothing judged)."""
import argparse
import os
import sys

import numpy as np
import pandas as pd

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rf_eval as E  # noqa: E402

FLYERS = ['e2cm5', 'e0cm5_dev', 'iaer1005', 'vb5_q05', 'e0p_def', 'crc5x_pool']      # CHECK: REH_criteria.md Section 2
NAME = dict(zip(FLYERS, ('E2', 'constant law', 'IAE', 'VB', 'PX4', 'Crocoll')))
T_OUT, STEP, N_REH, EP = 60.0, 30.0, 8, 0.2           # CHECK: Section 2; [s] GNSS epoch
KS, LEVELS, P_CV, FOLDS, REPS_CV = 1.4, (.02, .03, .04, .05), .03, 10, 20             # CHECK: Sections 3 and 4
GO, LOST_MAX, LEAK, BOOT, SEED, MIN_REH = 1.15, .05, 1.05, 400, 20261230, 3            # CHECK: Sections 4 to 6
EXACT, NEAR, TOL_E = ['g20', 'g50', 'tout20', 'tout50', 'pre95', 'mag_sd'], ['e20', 'e40'], .05     # CHECK: Section 9; [m]
CS = np.exp(np.arange(np.log(.05), np.log(30), .02))  # NUMERIC: values of c tried, 2 % apart


def curves(d, W):
    """Stop times [s] for the scales 0.1 ... 10, stopped in time or not, time inside W/2 (60 s at most), ln(needed scale), of every row."""
    G = EP*np.array([list(map(int, s.split())) for s in d[f'g{W}'].astype(str)], float); t = d[f'tout{W}'].to_numpy(float); ok = G < t[:, None] - 1e-9
    j = np.where(ok.all(1), -1, G.shape[1] - 1 - np.argmax(~ok[:, ::-1], 1)); need = np.where(j < 0, .1, np.minimum((j + 2)/10, 10.))
    return G, ok, np.minimum(np.nan_to_num(t, posinf=60.), 60.), np.log(need)


def usable(r):
    return (r.pre95 <= E.PRE95) & (r.mag_sd <= E.MAG_SD)


def prepare(tg, rh, W, flyer, last=N_REH, other=False):
    """The targets of one filter and, for each, the ln(needed scale) and the times inside of its own usable rehearsals. other: those of the same vehicle's other flight instead."""
    q = tg[tg.flyer == flyer].sort_values(E.KEY).reset_index(drop=True); r = rh[(rh.flyer == flyer) & usable(rh)].reset_index(drop=True); G, ok, ti, y = curves(q, W); _, _, rt, ry = curves(r, W)
    by = {i: (r.cut.to_numpy()[g], ry[g], rt[g]) for i, g in r.groupby('log_id').indices.items()}; R, T = [], []
    for v, i, c in q[E.KEY].itertuples(index=False):
        if other:
            o = [x for x in q.log_id[q.vehicle == v].unique() if x != i and x in by]; a = (by[o[0]][1], by[o[0]][2]) if o else (np.zeros(0), np.zeros(0))
        else:
            u, yy, tt = by.get(i, (np.zeros(0),)*3); s = np.argsort(u); u, yy, tt = u[s], yy[s], tt[s]; d = np.abs(u[:, None] - (c - T_OUT - STEP*np.arange(last))) if len(u) else np.ones((1, last)); m = [k for k, w in zip(d.argmin(0), d.min(0)) if w < .01]; a = (yy[m], tt[m])      # each of the target's own cuts once
        R.append(a[0]); T.append(a[1])
    return dict(veh=q.vehicle.to_numpy(), G=G, ok=ok, t=ti, y=y, R=R, T=T)


def shift(x, mu, ks=KS):
    return np.array([len(r)/(len(r) + ks)*(r.mean() - mu) if len(r) else 0. for r in x])


def table(D, z):
    """For every c: lost (outages x c) and safe time."""
    j = np.clip(np.ceil(np.round(CS[None]*np.exp(z)[:, None]*10, 6)).astype(int) - 1, 0, D['G'].shape[1] - 1); i = np.arange(len(z))[:, None]
    ok = D['ok'][i, j]; return ~ok, np.where(ok, np.minimum(D['G'][i, j], T_OUT), 0.)


def smallest(lost, p, n):
    w = np.where(lost <= np.floor(p*n + 1e-9))[0]; return int(w[0]) if len(w) else len(CS) - 1


def mean_safe(tb, i=None):
    L, S = tb if i is None else (tb[0][i], tb[1][i]); n = len(L); l, s = L.sum(0), S.mean(0); return float(np.mean([s[smallest(l, p, n)] for p in LEVELS]))


def gain(a, b, veh, reps=BOOT):
    """Mean safe time of table a over table b: (ratio, 5 %, 95 %)."""
    U, code = np.unique(veh, return_inverse=True); rows = [np.where(code == k)[0] for k in range(len(U))]; rng = np.random.default_rng(SEED); r = []
    for _ in range(reps):
        i = np.concatenate([rows[k] for k in rng.integers(0, len(U), len(U))]); r.append(mean_safe(a, i)/mean_safe(b, i))
    return (mean_safe(a)/mean_safe(b), *(map(float, np.percentile(r, (5, 95))) if reps else (np.nan, np.nan)))


def out_of_sample(D):
    """Share lost and mean safe time in vehicles that did not calibrate: one scale, rehearsals."""
    U, code = np.unique(D['veh'], return_inverse=True); rng = np.random.default_rng(SEED); s = np.zeros((2, 2)); n = len(code)
    for _ in range(REPS_CV):
        fold = (rng.permutation(len(U)) % FOLDS)[code]
        for k in range(FOLDS):
            tr, te = fold != k, fold == k
            for h in (0, 1):
                L, S = table(D, shift(D['R'], D['y'][tr].mean()) if h else np.zeros(n)); c = smallest(L[tr].sum(0), P_CV, tr.sum()); s[h] += [L[te, c].sum(), S[te, c].sum()]
    return s/(REPS_CV*n)


def permuted(D, reps=20):
    """Control: every target gets the rehearsals of a target of another vehicle."""
    rng = np.random.default_rng(SEED); v = D['veh']; n = len(v); mu = D['y'].mean(); one = table(D, np.zeros(n)); g = []
    for _ in range(reps):
        p = rng.permutation(n)
        for i in np.where(v[p] == v)[0]:
            p[i] = rng.choice(np.where(v != v[i])[0])
        g.append(mean_safe(table(D, shift([D['R'][k] for k in p], mu)))/mean_safe(one))
    return float(np.mean(g))


def checks(tg, rh, again, full):
    out = []; m = again.merge(full, on=['log_id', 'cut', 'flyer'], suffixes=('', '_rf'), how='left')
    a, b = (m[[c + x for c in EXACT[2:] + NEAR]].to_numpy(float) for x in ('', '_rf')); n = len(EXACT) - 2                   # Section 9: what is judged is identical, the position error within TOL_E
    text = [bool((m[c].astype(str) == m[c + '_rf'].astype(str)).all()) for c in EXACT[:2]]; e = float(np.nanmax(np.abs(a[:, n:] - b[:, n:]))) if len(m) else np.inf
    same = len(m) > 0 and all(text) and np.array_equal(a[:, :n], b[:, :n], equal_nan=True) and np.array_equal(np.isnan(a), np.isnan(b)) and e <= TOL_E
    out.append(('C1', bool(same), f'{len(m)} rows of {again.log_id.nunique()} logs replayed again: ' + (f'{", ".join(EXACT)} identical, position error within {e:.3f} m' if same else 'NOT as in the RF table')))
    out.append(('C2', bool((pd.concat([rh, again]).gnss_after == 0).all()), 'no GNSS sample reached a filter after a cut'))
    n = rh.groupby(['log_id', 'cut']).flyer.agg(lambda s: sorted(s) == sorted(FLYERS)); D = prepare(tg, rh, 20, FLYERS[0]); k = np.array([len(x) for x in D['R']])
    out.append(('C3', bool(n.all() and (k >= MIN_REH).mean() >= .95), f'{int(n.sum())} of {len(n)} rehearsal cuts hold each of the {len(FLYERS)} filters once; usable rehearsals per target {k.min()} to {k.max()}, median {np.median(k):.0f}, at least {MIN_REH} in {100*(k >= MIN_REH).mean():.0f} %'))
    p = permuted(D); out.append(('C4', p < LEAK, f'control, rehearsals of other vehicles: G = {p:.3f}'))
    return out


def compare(D, z, reps=BOOT):
    return gain(table(D, z), table(D, np.zeros(len(z))), D['veh'], reps)


def evaluate(tg, rh):
    D = prepare(tg, rh, 20, FLYERS[0]); mu = D['y'].mean(); one, reh = table(D, np.zeros(len(D['y']))), table(D, shift(D['R'], mu)); g = gain(reh, one, D['veh']); s = out_of_sample(D); f = lambda x: f'{x[0]:.3f} [{x[1]:.3f}, {x[2]:.3f}]'
    go = g[0] >= GO and g[1] > 1 and s[1, 0] <= LOST_MAX
    L = [f'MEASURE E2, +-10 m, {len(D["y"])} outages, {len(set(D["veh"]))} vehicles: mean safe time {mean_safe(one):.1f} s with one scale, {mean_safe(reh):.1f} s with rehearsals, G = {f(g)}',
         f'SAFETY out of sample ({100*P_CV:.0f} % allowed): one scale {100*s[0, 0]:.1f} % lost, {s[0, 1]:.1f} s; rehearsals {100*s[1, 0]:.1f} % lost, {s[1, 1]:.1f} s',
         'READING (REH_criteria.md Section 6): ' + ('GO: stage 2 may be written, the user is asked before it' if go else 'STOP: rehearsals are no main contribution'), '-- beside it, no reading --']
    for W in (20, 50):
        X = {}
        for x in FLYERS:
            Q = prepare(tg, rh, W, x); X[x] = Q, table(Q, shift(Q['R'], Q['y'].mean())); o = out_of_sample(Q)
            rk = pd.Series(Q['y']).corr(pd.Series([r.mean() if len(r) else np.nan for r in Q['R']]), method='spearman')
            L.append(f'+-{W//2} m {NAME[x]:12s}: G = {f(gain(X[x][1], table(Q, np.zeros(len(Q["y"]))), Q["veh"]))}; {mean_safe(X[x][1]):.1f} s; out of sample {100*o[1, 0]:.1f} % lost, {o[1, 1]:.1f} s (one scale {100*o[0, 0]:.1f} %, {o[0, 1]:.1f} s); rank correlation {rk:.2f}; really inside {Q["t"].mean():.1f} s')
        L += [f'+-{W//2} m E2 / {NAME[x]}, both with rehearsals: {f(gain(X[FLYERS[0]][1], X[x][1], D["veh"]))}' for x in FLYERS[1:]]
        for n in (1, 2, 4):
            Q = prepare(tg, rh, W, FLYERS[0], last=n); L.append(f'+-{W//2} m E2, only the last {n}: G = {f(compare(Q, shift(Q["R"], Q["y"].mean())))}')
        Q = prepare(tg, rh, W, FLYERS[0], other=True); m = np.array([len(r) > 0 for r in Q['R']]); sub = lambda D: {k: ([v[i] for i in np.where(m)[0]] if isinstance(v, list) else v[m]) for k, v in D.items()}
        if m.sum() > 20:
            for nm, A in (('other flight of the vehicle', sub(Q)), ('own flight, same targets', sub(X[FLYERS[0]][0]))):
                L.append(f'+-{W//2} m E2, {nm} ({m.sum()} targets): G = {f(compare(A, shift(A["R"], A["y"].mean())))}')
        Q = X[FLYERS[0]][0]; lt = np.log(np.maximum(Q['t'], EP)); mu = lt.mean(); z = np.array([len(r)/(len(r) + KS)*(np.log(np.maximum(r, EP)).mean() - mu) + mu if len(r) else mu for r in Q['T']]); T = np.minimum(CS[None]*np.exp(z)[:, None], T_OUT); lost = Q['t'][:, None] <= T + 1e-9; lost &= ~((T >= T_OUT) & (Q['t'][:, None] >= T_OUT))
        tb = lost[:, ::-1], np.where(lost, 0., T)[:, ::-1]      # the time grows with c: the first column with few enough losses is the longest time
        L.append(f'+-{W//2} m E2, stop after a time from the rehearsals, no covariance: / one scale {f(gain(tb, table(Q, np.zeros(len(lt))), Q["veh"]))}')
    return dict(G=g, lost=float(s[1, 0]), go=bool(go)), L


def targets(path):
    d = E.compass(pd.read_csv(path, dtype={'vehicle': str, 'log_id': str}))[0]; ck, keep = E.checks(d, 'dev'); assert all(o for _, o, _ in ck), 'the RF table does not pass its own checks'
    return keep[keep.flyer.isin(FLYERS)]


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter); ap.add_argument('--targets', required=True); ap.add_argument('--rehearsals', required=True); a = ap.parse_args(argv)
    full = pd.read_csv(a.targets, dtype={'vehicle': str, 'log_id': str}); tg = targets(a.targets); r = pd.read_csv(a.rehearsals, dtype={'log_id': str, 'name': str}); t = r.name.str.endswith('__t')
    ck = checks(tg, r[~t & r.log_id.isin(set(tg.log_id))], r[t], full)
    for k, ok, s in ck:
        print(f'{k} {"PASS" if ok else "FAIL"}: {s}')
    if not all(ok for _, ok, _ in ck):
        print('CHECK FAIL: nothing judged'); return 1
    print('\n'.join(evaluate(tg, r[~t])[1])); return 0


if __name__ == '__main__':
    sys.exit(main())
