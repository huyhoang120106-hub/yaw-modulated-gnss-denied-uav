"""Evaluation of the diagnosis run rec5 (analysis/staged/env/REC5_criteria.md): reads the CSV files of rec5_replay.m. Diagnosis on dev segments, never a result for the paper.
  python3 -I rec5_eval.py --replay a.csv [b.csv ...] --segments data/s3_segments.csv
  python3 -I rec5_eval.py --selftest"""
import argparse
import sys

import numpy as np
import pandas as pd

CLASSES = ('light', 'moderate', 'strong')
LOST_M = 10.0       # CHECK: W 20, the position error at which a flight is lost
GROW_S = 10.0       # CHECK: growth of the position error over the first 10 s
GAIN = 0.15         # CHECK: criterion H
REPS, SEED = 2000, 20261223      # NUMERIC


def per_flight(d):
    """-> one row per flight and variant: g2 = mean square growth of the position error (N, E) from the entry to 10 s, t10 = first time the error exceeds 10 m (censored at the last sample)"""
    out = []
    for (f, v), q in d.groupby(['f', 'v']):
        q = q.sort_values('t')
        a, b = q[q.t == 0], q[q.t == GROW_S]
        if len(a) != 1 or len(b) != 1:
            raise SystemExit(f'{f} {v}: no sample at the entry or at {GROW_S} s')
        g = b[['eN', 'eE']].to_numpy()[0] - a[['eN', 'eE']].to_numpy()[0]
        p = q[q.t >= 0]
        far = p[np.hypot(p.eN, p.eE) > LOST_M]
        out.append(dict(seed=int(f.rsplit('_', 1)[1]), v=v, g2=float((g ** 2).mean()), t10=float(far.t.iloc[0]) if len(far) else float(p.t.iloc[-1])))
    return pd.DataFrame(out)


def ratio(a, b, day, stat):
    """stat(a) / stat(b) of paired flights with a day-block bootstrap 90 % interval"""
    u, inv = np.unique(day, return_inverse=True)
    idx = [np.flatnonzero(inv == i) for i in range(len(u))]
    rng = np.random.default_rng(SEED)
    r = []
    for _ in range(REPS):
        k = np.concatenate([idx[i] for i in rng.integers(0, len(u), len(u))])
        r.append(stat(a[k]) / stat(b[k]))
    return stat(a) / stat(b), *np.percentile(r, [5, 95])


def evaluate(d, seg):
    p = per_flight(d)
    s = seg.set_index('seed')
    p['cls'] = s['class'].reindex(p.seed).to_numpy()
    p['day'] = (s.source.astype(str) + '_' + s.day.astype(str)).reindex(p.seed).to_numpy()
    rms, L, res = (lambda x: np.sqrt(x.mean())), [], {}
    for v in sorted(set(p.v), key=lambda x: (x != 'base', x)):
        for c in CLASSES:
            q = p[(p.v == v) & (p.cls == c)].sort_values('seed')
            b = p[(p.v == 'base') & (p.cls == c)].sort_values('seed')
            if not len(q) or list(q.seed) != list(b.seed):
                raise SystemExit(f'{v} {c}: not the same flights as base')
            g = ratio(q.g2.to_numpy(), b.g2.to_numpy(), b.day.to_numpy(), rms)
            t = ratio(q.t10.to_numpy(), b.t10.to_numpy(), b.day.to_numpy(), np.median)
            res[v, c] = (g, t)
            L.append(f'{v:18s}{c:9s} n {len(q):2d} growth 10 s {rms(q.g2.to_numpy()):.2f} m, / base {g[0]:.3f} [{g[1]:.3f}, {g[2]:.3f}] | time to 10 m: median {q.t10.median():.1f} s, 10th pct {q.t10.quantile(.1):.1f} s, median / base {t[0]:.3f} [{t[1]:.3f}, {t[2]:.3f}]')
    g = res['preInf_post1', 'strong'][0]
    h = bool(g[0] <= 1 - GAIN and g[2] < 1)
    L.append(f'H (the drag measurement before the loss spoils E2 in strong wind): growth with it off before the entry / as flown = {g[0]:.3f} [{g[1]:.3f}, {g[2]:.3f}], needs <= {1 - GAIN:.2f} and upper end < 1: ' + ('SUPPORTED' if h else 'NOT SUPPORTED'))
    return h, L


def load(files):
    return pd.concat([pd.read_csv(f, header=None, names=['f', 'v', 't', 'eN', 'eE', 'vN', 'vE']) for f in files], ignore_index=True)


def selftest():
    rng = np.random.default_rng(1)
    seg = pd.DataFrame(dict(seed=range(1, 61), source='a', day=np.arange(60) // 3, **{'class': np.repeat(CLASSES, 20)}))
    def table(k):
        rows = []
        for sd in seg.seed:
            a = rng.normal(0, .06, 2)
            for v, m in (('base', 1.0), ('preInf_post1', k)):
                rows += [(f'rec5_e2cm5_{sd}', v, float(t), .5 + m * a[0] * t * t / 2, m * a[1] * t * t / 2, 0, 0) for t in range(-5, 61)]
        return pd.DataFrame(rows, columns=['f', 'v', 't', 'eN', 'eE', 'vN', 'vE'])
    ok = [evaluate(table(.5), seg)[0], not evaluate(table(1.0), seg)[0], not evaluate(table(.9), seg)[0]]
    p = per_flight(table(.5))
    b, h = p[p.v == 'base'].sort_values('seed'), p[p.v != 'base'].sort_values('seed')
    ok += [np.allclose(h.g2.to_numpy() * 4, b.g2.to_numpy()), bool((h.t10.to_numpy() >= b.t10.to_numpy()).all())]
    try:
        evaluate(table(.5).iloc[70:], seg)
        ok.append(False)
    except SystemExit:
        ok.append(True)
    print('rec5_eval selftest: ' + ('ALL PASS' if all(ok) else f'FAIL {ok}'))
    return 0 if all(ok) else 1


if __name__ == '__main__':
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('--replay', nargs='+')
    ap.add_argument('--segments', default='data/s3_segments.csv')
    ap.add_argument('--selftest', action='store_true')
    a = ap.parse_args()
    if a.selftest:
        sys.exit(selftest())
    print('\n'.join(evaluate(load(a.replay), pd.read_csv(a.segments))[1]))
