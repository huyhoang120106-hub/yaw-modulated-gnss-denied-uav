"""Stage SPEED (analysis/staged/env/SPEED_criteria.md), run spd: does E2 fly farther by choosing its own speed after the GNSS loss? 139 dev segments, eight flyers at 5, 8, 11 and 14 m/s, e2cm5_va.
Dev numbers: they decide whether the stage goes on and what may be claimed. Never a paper result.

  python3 -I spd_eval.py --flights spd_flights.csv --corr spd_corr.csv --features spd_features.csv --plan spd_plan.csv --segments ../../analysis/staged/env/V5_dev_segments.csv [--tests-green] [--out r.txt]

A strategy = a flyer at a fixed speed ('e2cm5@v08') or at its own choice ('e2cm5@own': per segment the flight at the speed its own plan picked). Every strategy has ONE scale c, cross-fitted over two halves
of whole days (v5_eval.cross) and re-chosen in every bootstrap replicate. The best strategy of a rival family is the one with the largest mean S on these same flights: after the fact, in the rival's favour.
Exit code: 0 mechanics PASS (GO or STOP is printed), 1 FAIL (no ratio printed), 2 INCOMPLETE.
"""
import argparse
import os
import sys

import numpy as np
import pandas as pd

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import c0_eval as C  # noqa: E402
import c0e_eval as CE  # noqa: E402
import cond_eval as K  # noqa: E402
import dg2_eval as E2  # noqa: E402
import dg_eval as D  # noqa: E402
import s5_eval as S5  # noqa: E402
import s78_eval as S78  # noqa: E402
import v5_eval as V5  # noqa: E402

OURS = 'e2cm5'
SPEEDS = {'v05': 5.0, 'v08': 8.0, 'v11': 11.0, 'v14': 14.0}                    # n3.pass.grid (config/p3n_params.m)
BASES = (OURS, 'e0cm5_pool', 'iaer1005', 'iaer1005_q10', 'vb5', 'vb5_q05', 'e0p_def_cm', 'e0p_def_hd')
FLYERS = tuple(f'{b}_{v}' for b in BASES for v in SPEEDS) + (OURS + '_va',)     # the order of experiments/p3d/spd_flyers.m
FAMILY = dict(IAE=('iaer1005', 'iaer1005_q10'), VB=('vb5', 'vb5_q05'), PX4=('e0p_def_cm', 'e0p_def_hd'), LAW=('e0cm5_pool',))
OWN = OURS + '@own'
KINDS = tuple(SPEEDS) + ('own',)
G1_MIN = 1.5                                                                    # CHECK: G1, lower bound of S(E2 own) / S(E2 at 5 m/s)
C1 = 10                                                                         # column of the scale c = 1
REPS = D.BOOT_REPS
W_MAIN = 20
PLAN_COLS = ('seed', 'flyer', 'entered', 't_speed', 'v_pass', 'v_sel20', 'v_sel50', 'gs60', 'xt60') + tuple(f'D{w}_{i}' for w in (20, 50) for i in range(1, 5))


def base_of(f):
    return f.rsplit('_', 1)[0]


def close(a, b, rel=CE.X_REL):
    a, b = np.asarray(a, float), np.asarray(b, float)
    return (np.isnan(a) & np.isnan(b)) | (np.abs(a - b) <= rel * np.maximum(np.abs(a), np.abs(b)))


# ---------------------------------------------------------------- mechanics
def mechanics(fl, ft, co, pl, green):
    rep = K.mechanics(fl, ft, 'spd', green, FLYERS, 0)

    def add(n, bad, m):
        rep.add(n, S5.FAIL if bad else S5.PASS, m + (f' -> {len(bad)}: {bad[:6]}' if bad else ''))
    miss = [c for c in PLAN_COLS if c not in pl.columns] + [c for c in ('n_law_app',) if c not in fl.columns]
    if miss:
        rep.add('SP0', S5.NOT_EVAL, f'tables lack {miss}')
        return rep
    key = ['seed', 'flyer']
    p = pl.set_index(key)
    add('SP0', [] if sorted(p.index) == sorted((s, f) for s in V5.V5_SEEDS for f in FLYERS) and sorted(map(tuple, co[key].values)) == sorted(map(tuple, ft[key].values)) else ['rows'],
        'one plan row per flight; the judged table has the same flights as the standard one')
    if rep.rows[-1][1] == S5.FAIL:
        return rep
    en = p[p.entered == 1]
    lab = np.array([SPEEDS.get(f.rsplit('_', 1)[1], np.nan) for f in en.index.get_level_values('flyer')])
    want = np.where(np.isnan(lab), en.v_sel20, lab)                              # _va flies its own choice for W 20
    ok = np.isfinite(en.t_speed) & (en.v_pass == want)
    add('SP1', [f'{f}:{s}' for s, f in en.index[~ok]], 'every entered flight took its decision and flew the speed in its name (e2cm5_va: the speed it chose)')
    x, cols, bad = ft.set_index(key), ['L20', 'L50', f'ds20_{C1}', f'ds50_{C1}'], []
    for s in V5.V5_SEEDS:
        a, v = (s, OURS + '_va'), p.v_pass.get((s, OURS + '_va'))
        n = [k for k, q in SPEEDS.items() if q == v]
        b = (s, f'{OURS}_{n[0]}') if n else None
        if b is None or (a in x.index) != (b in x.index) or (a in x.index and not close(x.loc[a, cols], x.loc[b, cols]).all()):
            bad.append(s)
    add('SP2', bad, 'the choice on board gives the same flight as the offline selection (L20, L50, stop at c = 1)')
    bad, dc = [], [c for c in PLAN_COLS if c[0] == 'D']
    q = pl[pl.t_speed.notna()].assign(base=[base_of(f) for f in pl[pl.t_speed.notna()].flyer])
    for (s, b), g in q.groupby(['seed', 'base']):
        r = g.iloc[0]
        if not ((g.v_sel20 == r.v_sel20) & (g.v_sel50 == r.v_sel50)).all() or not close(g[dc], np.tile(r[dc].astype(float), (len(g), 1))).all():
            bad.append(f'{b}:{s}')
    add('SP3', bad, 'the plan of a flyer is the same in all its flights of a segment')
    d = C.numeric(fl)
    d = d[d.entered == 1]
    e2 = d.flyer.map(base_of) == OURS
    ok = np.where(e2, d.n_law_app >= 1, d.n_law_app.fillna(0) == 0)
    add('SP4', [f'{f}:{int(s)}' for s, f in zip(d.seed[~ok], d.flyer[~ok])], 'only e2cm5 applied an identified wind law')
    return rep


# ---------------------------------------------------------------- strategies
def strategies(t, pl, w):
    """The export table t with the flyer column renamed to strategies; '@own' = per segment the flight at the speed of the flyer's own plan for the corridor w (no plan: 5 m/s)."""
    out = [t[t.flyer.isin([f'{b}_{v}' for b in BASES for v in SPEEDS])].assign(flyer=lambda d: [f"{base_of(f)}@{f.rsplit('_', 1)[1]}" for f in d.flyer])]
    name = {q: v for v, q in SPEEDS.items()}
    pick = {}
    for b in BASES:
        r = pl[pl.flyer == f'{b}_v05'].set_index('seed')[f'v_sel{w}']
        pick[b] = {s: name.get(r.get(s, np.nan), 'v05') for s in V5.V5_SEEDS}
        g = t[t.flyer.map(base_of) == b]
        out.append(g[[f == f'{b}_{pick[b][s]}' for s, f in zip(g.seed, g.flyer)]].assign(flyer=f'{b}@own'))
    return pd.concat(out, ignore_index=True), pick


def label(lo, hi):
    return 'AHEAD' if lo > 1 else 'BEHIND' if hi < 1 else 'LEVEL'


def judge(t, pl, seg, w, reps):
    al, pick = strategies(t, pl, w)
    names = [f'{b}@{k}' for b in BASES for k in KINDS]
    folds, codes = V5.fold_ids(seg), S78.day_codes(seg)
    rows = [np.flatnonzero(folds == k) for k in range(V5.K_FOLDS)]
    fds = {f: S78.FlyerData(al, seg, f) for f in names}
    cf = V5.cross(fds, rows, w)
    per = {f: E2.per_segment(cf, f, len(seg)) for f in names}
    m = {f: float(per[f][0].mean()) for f in names}
    inf = {f: bool(np.any(cf[f]['inf'])) for f in names}                       # no scale of the grid keeps the loss at 5 % on a selection half: not at equal safety

    def top(cand):
        cand = list(cand)
        return max([f for f in cand if not inf[f]] or cand, key=m.get)
    best = {fam: top(f'{b}@{k}' for b in mem for k in KINDS) for fam, mem in FAMILY.items()}
    fix = top(f'{OURS}@{v}' for v in SPEEDS)
    cmp_ = [f'{OURS}@v05', fix] + list(best.values())
    sub = {f: fds[f] for f in dict.fromkeys([OWN] + cmp_)}
    bt = V5.bootstrap(sub, codes, folds, [(OWN, f) for f in dict.fromkeys(cmp_)], w, reps)
    R = {f: (E2.ratio(cf, OWN, f),) + D.interval(bt[(OWN, f)])[:2] for f in dict.fromkeys(cmp_)}
    return dict(names=names, per=per, mean=m, lost={f: int(per[f][1].sum()) for f in names}, c={f: [S78.CF[i] for i in cf[f]['c']] for f in names}, inf=inf, best=best, fix=fix, R=R, pick=pick,
                own={f: (float(fds[f].S[w][:, C1 - 1].mean()), int(fds[f].lost[w][:, C1 - 1].sum())) for f in names}, fds=fds)


def gates(J, n):
    r = {'G1': J['R'][f'{OURS}@v05'][1] >= G1_MIN, 'G2': all(J['R'][J['best'][f]][1] > 1 for f in ('IAE', 'VB', 'PX4')), 'G3': J['own'][OWN][1] <= V5.g3_limit(n)}
    r['G0'] = not J['inf'][OWN]
    r['GO'] = all(r.values())
    r['G4'], r['G5'] = label(*J['R'][J['fix']][1:]), label(*J['R'][J['best']['LAW']][1:])
    return {k: v if isinstance(v, str) else bool(v) for k, v in r.items()}


# ---------------------------------------------------------------- report
def table_lines(J, w, seg, what):
    cls, n = seg['class'].astype(str).to_numpy(), len(seg)
    out = [f'W {w} (+-{w // 2} m), {what}, {n} segments: mean safe distance at equal safety (lost), one scale per strategy cross-fitted by day; then own bound as it is (c = 1); ! = no scale keeps the loss at 5 %, not at equal safety, never the best']
    for b in BASES:
        out.append(f'  {b:13s}' + ' | '.join(f"{k} {J['mean'][f'{b}@{k}']:5.0f} m ({J['lost'][f'{b}@{k}']:2d}{'!' if J['inf'][f'{b}@{k}'] else ''}) c1 {J['own'][f'{b}@{k}'][0]:4.0f} ({J['own'][f'{b}@{k}'][1]:2d})" for k in KINDS))
    s = J['per'][OWN][0]

    def line(n_, f):
        p, lo, hi = J['R'][f]
        den = [J['per'][f][0][cls == k].sum() for k in ('light', 'moderate', 'strong')]
        part = ' / '.join(f'{s[cls == k].sum() / d:.2f}' if d > 0 else '-' for k, d in zip(('light', 'moderate', 'strong'), den))
        return f'  {OWN} / {f} ({n_}): {p:.3f} [{lo:.3f}, {hi:.3f}] {label(lo, hi)} | light / moderate / strong {part}'
    return out + [line('E2 at 5 m/s', f'{OURS}@v05'), line('best fixed speed of E2', J['fix'])] + [line(f'best of {f}', b) for f, b in J['best'].items()]


def report(co, ft, pl, seg, reps=REPS):
    n, out, T = len(seg), [], {}
    for w in (W_MAIN, 50):
        T[w] = judge(co, pl, seg, w, reps)
        out += table_lines(T[w], w, seg, 'judged table (leaving the corridor counts as lost)') + ['']
    T['est'] = judge(ft, pl, seg, W_MAIN, reps)
    out += table_lines(T['est'], W_MAIN, seg, 'S8 definition (estimation error only), no rule') + ['']
    g = T['gates'] = gates(T[W_MAIN], n)
    J = T[W_MAIN]
    out += ['RULES (SPEED_criteria.md Section 5, W 20, judged table):',
            f"  G0 E2 own choice has a scale that keeps the loss at 5 % on both halves: {'MET' if g['G0'] else 'NOT MET'}",
            f"  G1 gain: lower bound {J['R'][f'{OURS}@v05'][1]:.3f} >= {G1_MIN}: {'MET' if g['G1'] else 'NOT MET'}",
            '  G2 lead: lower bounds ' + ', '.join(f"{f} {J['R'][J['best'][f]][1]:.3f} ({J['best'][f]})" for f in ('IAE', 'VB', 'PX4')) + f" > 1: {'MET' if g['G2'] else 'NOT MET'}",
            f"  G3 no calibration: lost at c = 1 {J['own'][OWN][1]} of {n}, at most {V5.g3_limit(n)}: {'MET' if g['G3'] else 'NOT MET'}",
            f"  STAGE SPEED: {'GO' if g['GO'] else 'STOP'}",
            f"  G4 choice against the best fixed speed: {g['G4']} -> " + dict(AHEAD='"E2 chooses its speed" may be claimed', LEVEL='self-chosen speed is not a contribution', BEHIND='use the fixed speed')[g['G4']],
            f"  G5 law: {g['G5']} -> " + ('learning the wind law pays at speed' if g['G5'] == 'AHEAD' else 'no claim that learning the law pays at speed'), '']
    return out + describe(co, ft, pl, seg, J), T


def describe(co, ft, pl, seg, J):
    cls = dict(zip(seg.seed, seg['class'].astype(str)))
    out = ['DESCRIPTIVE (no rule):']
    for b in BASES:
        c = pd.Series(J['pick'][b])
        out.append(f'  {b} own choice at W 20: ' + '; '.join(k + ' ' + ', '.join(f'{v} {int((c[[s for s in c.index if cls[s] == k]] == v).sum())}' for v in SPEEDS) for k in ('light', 'moderate', 'strong')))
    en = pl[pl.entered == 1].copy()
    en['v'] = [f.rsplit('_', 1)[1] for f in en.flyer]
    for v in SPEEDS:
        d = en[(en.v == v)]
        e = d[d.flyer == f'{OURS}_{v}']
        out.append(f'  {v}: over ground {e.gs60.median():.1f} m/s median, {e.gs60.quantile(0.05):.1f} 5th percentile (e2cm5); more than 10 m off the line within 60 s: '
                   + ', '.join(f"{b} {int((d[d.flyer == f'{b}_{v}'].xt60 > 10).sum())}" for b in BASES))
    q = pl[pl.flyer == OURS + '_va'].set_index('seed')
    x = ft[ft.flyer == OURS + '_va'].set_index('seed')
    for w in (20, 50):
        i = q.v_pass.map({v: k + 1 for k, v in enumerate(SPEEDS.values())})
        pred = pd.Series({s: q.at[s, f'D{w}_{int(i[s])}'] for s in x.index if np.isfinite(i[s])}, dtype=float)
        r = (x[f'ds{w}_{C1}'].reindex(pred.index) / pred).dropna()
        out.append(f'  flown own stop / predicted (e2cm5_va, W {w}, {len(r)} flights): median {r.median():.2f}, 5-95 % {r.quantile(0.05):.2f}-{r.quantile(0.95):.2f}')
    if 'nees60' in ft.columns:
        for b in BASES:
            out.append(f'  NEES 60 s after the entry, median (1.39 for a consistent filter): {b} ' + ', '.join(f"{v} {ft[ft.flyer == f'{b}_{v}'].nees60.median():.2f}" for v in SPEEDS))
    return out


def main(argv=None):
    ap = argparse.ArgumentParser()
    for a in ('--flights', '--corr', '--features', '--plan', '--segments'):
        ap.add_argument(a, required=True)
    ap.add_argument('--tests-green', action='store_true')
    ap.add_argument('--out')
    a = ap.parse_args(argv)
    seg = V5.load_segments(a.segments)
    fl, pl = pd.read_csv(a.flights), pd.read_csv(a.plan)
    co, ft = S78.load_features([a.corr]), S78.load_features([a.features])
    rep = mechanics(fl, ft, co, pl, a.tests_green)
    v = rep.verdict()
    out = [f'{r[0]} {r[1]}: {r[2]}' for r in rep.rows] + [f'spd mechanics: {v}']
    out += report(co, ft, pl, seg)[0] if v == 'PASS' else ['no ratio is printed unless the mechanics pass']
    txt = '\n'.join(out)
    print(txt)
    if a.out:
        open(a.out, 'w').write(txt + '\n')
    return dict(PASS=0, FAIL=1, INCOMPLETE=2)[v]


if __name__ == '__main__':
    sys.exit(main())
