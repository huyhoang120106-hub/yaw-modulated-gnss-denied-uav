#!/usr/bin/env python3
"""XSITE (analysis/staged/env/XSITE_criteria.md): a safety scale found on the S7 flights of one wind site, judged on the S8 flights of the other sites. No flight, nothing is tuned.
  python3 -I xsite_eval.py --cal-features s7v5d_features.csv --cal-segments data/s7/s7_segments.csv --features s8_features.csv --segments S8_flights.csv --frozen S7_calib_v5d.json [--out f]
Exit 0 = checks PASS (the verdicts are in the text), 1 = a check failed (nothing is computed)."""
import argparse, json, os, sys
import numpy as np
import pandas as pd
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import s78_eval as E

OURS, PUB = 'e2cm5', ('iaer1005', 'vb5')
STRONG, PX4 = ('e0cm5', 'e0cm5_pool', 'iaer1005_q10', 'vb5_q05'), ('e0p_def', 'e0p_def_cm', 'e0p_def_hd')
FL = (OURS,) + PUB + STRONG + PX4
SITES, CLASSES = ('wfip2', 'asit', 'motus'), ('light', 'moderate', 'strong')
RATE = 17/600                   # CHECK: the frozen margin of S7_calib_v5d.json (a = 17 of 600)
LIMIT = 21/369                  # CHECK: P2 of S8 (x_max 21 of m_eff 369)
N_CTL, REPS, SEED = 48, 2000, 20261224          # NUMERIC


def seg_of(path):
    s = pd.read_csv(path)[['seed', 'class', 'source', 'day']].drop_duplicates().sort_values('seed').reset_index(drop=True)
    s['site'] = s.source.str.split('_').str[0]
    return s


class Set:
    """Lost and safe distance of every flyer, summed per day: rows = days, columns = the 40 scales."""
    def __init__(self, ft, seg):
        self.seg, (self.day, _) = seg, pd.factorize(seg.site + '|' + seg.day.astype(str))
        self.nd = self.day.max() + 1
        self.dsite = np.array([seg.site[np.argmax(self.day == d)] for d in range(self.nd)])
        self.F = {f: E.FlyerData(ft[ft.flyer == f], seg, f) for f in FL}
        self.n = np.bincount(self.day, minlength=self.nd).astype(float)

    def sums(self, W, mask=None):
        m = np.ones(len(self.seg), bool) if mask is None else mask
        g = lambda x: np.array([np.bincount(self.day[m], weights=x[m, j].astype(float), minlength=self.nd) for j in range(x.shape[1])]).T
        return {f: (g(d.lost[W]), g(d.S[W])) for f, d in self.F.items()}, np.bincount(self.day[m], minlength=self.nd).astype(float)


def pick(cnt, n):
    """cnt (r x 40) lost flights per scale, n (r) flights -> index of the smallest scale with at most floor(RATE n) lost; the last one if none."""
    ok = cnt <= np.floor(RATE*np.asarray(n) + 1e-9)[:, None]
    return np.where(ok.any(1), ok.argmax(1), cnt.shape[1] - 1)


def weights(ds, rng, reps):
    """reps + 1 day weights, resampled within each site; row 0 = the data as they are."""
    w = np.zeros((reps + 1, len(ds)))
    w[0] = 1
    for s in SITES:
        i = np.where(ds == s)[0]
        w[1:, i] = rng.multinomial(len(i), np.full(len(i), 1/len(i)), size=reps)
    return w


def transfer(A, B, W, homes, reps=REPS):
    """homes: {name: (mask of A's segments, mask of B's segments)} -> {flyer: dict idx, loss, dist (r x homes), worst, mean}; row 0 = point."""
    rng = np.random.default_rng(SEED)
    wa, wb = weights(A.dsite, rng, reps), weights(B.dsite, rng, reps)
    out = {f: dict(idx=[], loss=[], dist=[]) for f in FL}
    for ma, mb in homes.values():
        (sa, na), (sb, nb) = A.sums(W, ma), B.sums(W, mb)
        for f in FL:
            i = pick(wa@sa[f][0], wa@na)
            r = np.arange(len(i))
            n = wb@nb
            out[f]['idx'].append(i)
            out[f]['loss'].append((wb@sb[f][0])[r, i]/n)
            out[f]['dist'].append((wb@sb[f][1])[r, i]/n)
    for o in out.values():
        for k in ('idx', 'loss', 'dist'):
            o[k] = np.array(o[k]).T
        o['worst'], o['mean'] = o['loss'].max(1), o['dist'].mean(1)
    return out


def control(A, B, W, n_ctl=N_CTL, reps=REPS):
    """Loss on B's flights away from MoTUS after calibrations on whole days of ALL sites of A, n_ctl segments or just above."""
    rng = np.random.default_rng(SEED + 1)
    (sa, na), (sb, nb) = A.sums(W), B.sums(W, (B.seg.site != 'motus').to_numpy())
    w = np.zeros((reps, A.nd))
    for r in range(reps):
        p = rng.permutation(A.nd)
        w[r, p[:np.searchsorted(np.cumsum(na[p]), n_ctl) + 1]] = 1
    return {f: (sb[f][0].sum(0)/nb.sum())[pick(w@sa[f][0], w@na)] for f in FL}


def ci(x):
    return np.percentile(x[1:], [5, 95])


def claims(T, K, homes):
    """The rules of Section 3 -> dict of bool, lines."""
    e, L, c = T[OURS], [], {}
    m = list(homes).index('motus')
    c['C1'] = bool(e['worst'][0] <= LIMIT + 1e-12)
    L.append(f'  C1 E2 worst home {100*e["worst"][0]:.1f} % [{100*ci(e["worst"])[0]:.1f}, {100*ci(e["worst"])[1]:.1f}], limit {100*LIMIT:.2f} %: {"MET" if c["C1"] else "NOT MET"}')
    for k, fs in (('C2', PUB), ('C3', STRONG)):
        g = []
        for f in fs:
            o = T[f]
            d, q = o['worst'] - e['worst'], e['mean']/o['mean']
            v = bool(o['worst'][0] > LIMIT and ci(d)[0] > 0 and q[0] >= 1)
            g.append(v)
            L.append(f'  {k} {f:13s} worst home {100*o["worst"][0]:.1f} % | minus E2 {100*d[0]:+.1f} points [{100*ci(d)[0]:+.1f}, {100*ci(d)[1]:+.1f}] | distance E2 / it {q[0]:.3f} [{ci(q)[0]:.3f}, {ci(q)[1]:.3f}]: {"yes" if v else "no"}')
        c[k] = all(g)
    g = []
    for f in PX4:
        q, d = e['mean']/T[f]['mean'], T[f]['worst'] - e['worst']
        g.append(bool(ci(q)[0] > 1))
        L.append(f'  C4 {f:13s} distance E2 / it {q[0]:.3f} [{ci(q)[0]:.3f}, {ci(q)[1]:.3f}] | worst home {100*T[f]["worst"][0]:.1f} %, minus E2 {100*d[0]:+.1f} points [{100*ci(d)[0]:+.1f}, {100*ci(d)[1]:+.1f}]: {"yes" if g[-1] else "no"}')
    c['C4'] = all(g)
    hi = {f: np.percentile(K[f], 95) for f in (OURS,) + PUB + STRONG}
    v = {f: T[f]['loss'][0, m] for f in hi}
    c['C5'] = bool(all(v[f] > hi[f] for f in PUB) and v[OURS] <= hi[OURS])
    L.append('  C5 home MoTUS loss | control mean, 95th percentile [%]: ' + ', '.join(f'{f} {100*v[f]:.1f} | {100*K[f].mean():.1f}, {100*hi[f]:.1f}' for f in hi) + f': {"MET" if c["C5"] else "NOT MET"}')
    c['verdict'] = 'NONE' if not (c['C1'] and c['C2'] and c['C4']) else ('CONTRIBUTION' if c['C3'] else 'WEAK')
    L.append('  ' + ' '.join(f'{k} {"MET" if c[k] else "NOT MET"}' for k in ('C1', 'C2', 'C3', 'C4', 'C5')) + f' -> VERDICT {c["verdict"]}')
    return c, L


def table(T, homes, title):
    L = [title]
    for f in FL:
        o = T[f]
        L.append(f'  {f:13s} ' + ' | '.join(f'{h}: c {E.CF[o["idx"][0, j]]:.1f}, {100*o["loss"][0, j]:.1f} %, {o["dist"][0, j]:.0f} m' for j, h in enumerate(homes)) + f' | worst {100*o["worst"][0]:.1f} %, mean {o["mean"][0]:.1f} m')
    return L


def checks(sa, sb, fa, fb, A, frozen, prod=True):
    L = []
    ok = lambda n, v, t: L.append((n, bool(v), t))
    ok('X0', (not prod or (list(sa.seed) == list(range(94001, 94601)) and list(sb.seed) == list(range(93201, 93801)))) and not set(zip(sa.source, sa.day)) & set(zip(sb.source, sb.day))
       and set(sa.site) == set(SITES) == set(sb.site), f'{len(sa)} calibration and {len(sb)} judged segments, no common day, sites {sorted(set(sb.site))}')
    ok('X1', set(FL) <= set(fa.flyer) and set(FL) <= set(fb.flyer), 'the ten flyers in both tables')
    if frozen is not None:
        bad = [(f, W) for f in FL for W in (20, 50) if int(E.pick_global(A.F[f].lost[W], 17)[0]) != int(frozen['flyers'][f][f'W{W}']['idx'])]
        ok('X3', not bad, f'scales of all 600 S7 flights equal the frozen ones{": differ " + str(bad) if bad else ""}')
    return L


def main(argv=None):
    p = argparse.ArgumentParser()
    for a in ('--cal-features', '--cal-segments', '--features', '--segments', '--frozen'):
        p.add_argument(a, required=True)
    p.add_argument('--out')
    a = p.parse_args(argv)
    sa, sb, fa, fb = seg_of(a.cal_segments), seg_of(a.segments), pd.read_csv(a.cal_features), pd.read_csv(a.features)
    A, B = Set(fa, sa), Set(fb, sb)                     # X2: FlyerData raises when the loss grows with c
    ck = checks(sa, sb, fa, fb, A, json.load(open(a.frozen)))
    L = [f'{n} {"PASS" if v else "FAIL"}: {t}' for n, v, t in ck] + ['X2 PASS: the loss never grows with the scale']
    good = all(v for _, v, _ in ck)
    if good:
        L.append('S8 make-up: ' + ', '.join(f'{k[0]} {k[1]} {v}' for k, v in sb.groupby(['site', 'class']).size().items()))
        homes = {h: ((sa.site == h).to_numpy(), (sb.site != h).to_numpy()) for h in SITES}
        cl = {h: ((sa['class'] == h).to_numpy(), (sb['class'] != h).to_numpy()) for h in CLASSES}
        for W in (20, 50):
            T = transfer(A, B, W, homes)
            L += ['', *table(T, homes, f'W {W} (+-{W//2} m), calibrated at one site, flown at the two others (scale, lost, mean safe distance)')]
            L += claims(T, control(A, B, W), homes)[1]
            L += table(transfer(A, B, W, cl, reps=1), cl, f'W {W}, no rule: calibrated in one wind class, flown in the two others')
    else:
        L.append('checks FAIL: nothing is computed')
    s = '\n'.join(L)
    print(s)
    if a.out:
        open(a.out, 'w').write(s + '\n')
    return 0 if good else 1


if __name__ == '__main__':
    sys.exit(main())
