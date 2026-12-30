"""Stage LH (analysis/staged/env/LH_criteria.md): does E2 v2 beat EVERY competitor on longer horizons (wider
corridors W = 20, 50, 100, 200 m), farther and safer? No flight: AP_EXPORT's table with Wv = [20 50 100 200]
(results/env/lh_features.csv).

Per flyer and W, three ways to stop (none uses the truth at run time):
  own    its own 95 % bound as it comes (c = 1): the flyer as published / shipped;
  cal    its bound scaled by c, c chosen on the training segments (largest mean safe distance at training danger
         <= 5 %), applied to the test segments: every flyer gets the same fair calibration;
  fixed  one distance for all flights, the lower conformal 5 % quantile of the training L*.
Splits by segment, 5 folds stratified by class, 10 repeats (as AP). Safe distance S = stop distance if the true error
stayed within W/2 up to it, else 0 (danger). "Fair" = the better of cal and fixed, per flyer and W.
Ratios: E2 v2 / EACH competitor (paired bootstrap over segments, 2000, fixed seed); the rules use the smallest.
"""
import argparse
import os
import sys

import numpy as np
import pandas as pd
from sklearn.model_selection import StratifiedGroupKFold, StratifiedKFold

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from ap_predict import ALPHA, COMP, NAMES, OURS, boot_ratio, fixed_dpred, outcome  # noqa: E402

WV = (20, 50, 100, 200)
CF = np.round(np.arange(0.5, 4.0 + 1e-9, 0.1), 1)   # as AP_EXPORT
I_C1 = int(np.where(CF == 1.0)[0][0])
DANGER_MAX = 0.08       # CHECK: as AP's R-safe
DANGER_OWN = 0.10       # CHECK: as SD's R1 (twice the nominal 5 %)
DECISIVE_RATIO = 2.0    # CHECK: LH's 'decisive' point ratio
DECISIVE_LOWER = 1.5    # CHECK: LH's 'decisive' CI lower bound


def check_grid(df):
    """The stop-scale columns must match CF (review: the grid is not stored in the CSV)."""
    for W in WV:
        n = sum(1 for c in df.columns if c.startswith(f'ds{W}_'))
        assert n == len(CF), f'{n} ds{W}_* columns, CF has {len(CF)}: AP_EXPORT and lh_eval.CF differ'


def evaluate(df, reps=10, ours=OURS, comp=None, groups=None):
    """ours: our flyer; comp: the competitors (default COMP; [] gives ours alone on all its segments); groups: a mapping
    seed -> wind day (stage RN revision 6): the folds keep a day's segments together (no day in both training and test)."""
    comp = COMP if comp is None else comp
    check_grid(df)
    seeds = None
    for f in [ours] + comp:
        s = set(df.loc[(df.flyer == f) & df[[f'L{W}' for W in WV]].notna().all(axis=1), 'seed'])
        seeds = s if seeds is None else seeds & s
    seeds = np.array(sorted(seeds))
    cls = df.drop_duplicates('seed').set_index('seed').loc[seeds, 'cls'].values
    res = {}
    for f in [ours] + comp:
        d = df[df.flyer == f].set_index('seed').reindex(seeds)
        for W in WV:
            L = d[f'L{W}'].to_numpy(float)
            cen = d[f'cen{W}'].to_numpy(float)
            DS = d[[f'ds{W}_{i + 1}' for i in range(len(CF))]].to_numpy(float)
            DG = d[[f'dg{W}_{i + 1}' for i in range(len(CF))]].to_numpy(float)
            acc = {m: {'S': np.zeros(len(seeds)), 'g': np.zeros(len(seeds))} for m in ('cal', 'fixed')}
            for r in range(reps):
                if groups is None:
                    folds = StratifiedKFold(5, shuffle=True, random_state=r).split(seeds, cls)
                else:
                    folds = StratifiedGroupKFold(5, shuffle=True, random_state=r).split(
                        seeds, cls, [groups[s] for s in seeds])
                for tr, te in folds:
                    Str = np.nanmean(DS[tr] * (1 - DG[tr]), axis=0)
                    gtr = np.nanmean(DG[tr], axis=0)
                    ok = np.where(gtr <= ALPHA)[0]
                    jc = ok[np.argmax(Str[ok])] if len(ok) else int(np.argmin(gtr))
                    acc['cal']['S'][te] += DS[te, jc] * (1 - DG[te, jc]) / reps
                    acc['cal']['g'][te] += DG[te, jc] / reps
                    S, g = outcome(np.full(len(te), fixed_dpred(L[tr])), L[te], cen[te])
                    acc['fixed']['S'][te] += S / reps
                    acc['fixed']['g'][te] += g / reps
            acc['own'] = {'S': DS[:, I_C1] * (1 - DG[:, I_C1]), 'g': DG[:, I_C1]}
            fair = max(('cal', 'fixed'), key=lambda m: acc[m]['S'].mean())
            res[(f, W)] = {'acc': acc, 'fair': fair, 'L': L}
    return seeds, cls, res


def report(seeds, cls, res, log=print, ours=OURS, name=None, decide=True, comp=None, groups=None):
    """name: our flyer's label (default its NAMES entry); decide False: no LH decision line (other stages);
    comp: the competitors (default COMP, as EVALUATE; stage RN revision 5 adds their 60 m flights); groups: as EVALUATE,
    the bootstrap draws whole wind days."""
    comp = COMP if comp is None else comp
    g = None if groups is None else np.array([groups[s] for s in seeds])
    nm = name or NAMES.get(ours, ours)
    OURS_ = ours
    NAMES_ = {f: NAMES.get(f, NAMES.get(f[:-2], f) + ' 60m' if f.endswith('60') else f) for f in comp}
    log(f'LH: {len(seeds)} segments common to {nm} and the {len(comp)} competitors; W = {WV}')
    out = {}
    for W in WV:
        log(f'\nW {W} m: flyer | median L* [m] | own bound: mean S [m], danger % | cal: S, danger % | fixed: S, danger %')
        for f in [OURS_] + comp:
            a = res[(f, W)]['acc']
            log(f'  {(nm if f == OURS_ else NAMES_[f]):9s} | {np.median(res[(f, W)]["L"]):6.0f} | {a["own"]["S"].mean():6.1f} {100 * a["own"]["g"].mean():5.1f} | '
                f'{a["cal"]["S"].mean():6.1f} {100 * a["cal"]["g"].mean():5.1f} | {a["fixed"]["S"].mean():6.1f} {100 * a["fixed"]["g"].mean():5.1f}')
        o = res[(OURS_, W)]
        so = o['acc'][o['fair']]['S']
        rf, rs = [], []
        for f in comp:
            c = res[(f, W)]
            rf.append((f, boot_ratio(so, c['acc'][c['fair']]['S'], groups=g)))
            rs.append((f, boot_ratio(np.maximum(o['acc']['own']['S'], 1e-9), np.maximum(c['acc']['own']['S'], 1e-9),
                                     groups=g)))
        wf = min(rf, key=lambda x: x[1][0])
        ws = min(rs, key=lambda x: x[1][0])
        log(f'  fair (best of cal / fixed), {nm} / each: ' + '; '.join(f'{NAMES_[f]} {r[0]:.2f} [{r[1]:.2f}, {r[2]:.2f}]' for f, r in rf))
        log(f'  own bound (as shipped), {nm} / each:   ' + '; '.join(f'{NAMES_[f]} {r[0]:.2f} [{r[1]:.2f}, {r[2]:.2f}]' for f, r in rs))
        dg_o = o['acc']['own']['g'].mean()
        dg_c = [res[(f, W)]['acc']['own']['g'].mean() for f in comp]
        out[W] = {'fair_min': wf, 'own_min': ws, 'danger_fair': o['acc'][o['fair']]['g'].mean(), 'danger_own': dg_o,
                  'danger_own_comp': dg_c}
        log(f'  -> smallest fair ratio {wf[1][0]:.2f} [{wf[1][1]:.2f}, {wf[1][2]:.2f}] ({NAMES_[wf[0]]}); smallest own-bound ratio '
            f'{ws[1][0]:.2f} [{ws[1][1]:.2f}, {ws[1][2]:.2f}] ({NAMES_[ws[0]]}); {nm} danger fair {100 * out[W]["danger_fair"]:.1f} %, '
            f'own {100 * dg_o:.1f} % vs competitors {np.round(100 * np.array(dg_c), 1).tolist()} %')
        for cname in ['light', 'moderate', 'strong']:
            k = cls == cname
            log(f'     [logged] {cname}: {nm} fair S {so[k].mean():.1f} m; smallest-ratio competitor '
                f'{res[(wf[0], W)]["acc"][res[(wf[0], W)]["fair"]]["S"][k].mean():.1f} m')
    lab = {}
    for W in WV:
        r = out[W]['fair_min'][1]
        lab[W] = {'safe': out[W]['danger_fair'] <= DANGER_MAX,
                  'all': r[1] > 1,
                  'decisive': r[0] >= DECISIVE_RATIO and r[1] > DECISIVE_LOWER,
                  'safer_shipped': out[W]['danger_own'] <= DANGER_OWN and all(out[W]['danger_own'] < x for x in out[W]['danger_own_comp'])}
    grow = out[200]['fair_min'][1][1] > out[20]['fair_min'][1][0]
    log('\nLabels per W (LH_criteria.md):')
    for W in WV:
        log(f'  W {W}: safe {lab[W]["safe"]}; beats ALL (CI lower > 1) {lab[W]["all"]}; decisive over all (>= 2, CI lower > 1.5) '
            f'{lab[W]["decisive"]}; safer as shipped than all {lab[W]["safer_shipped"]}')
    log(f'  grows with the horizon (W 200 CI lower > W 20 point): {grow}')
    if all(lab[W]['safe'] for W in WV) and lab[200]['decisive'] and lab[100]['all'] and grow:
        dec = 'DECISIVE on long horizons over every competitor'
    elif all(lab[W]['safe'] for W in WV) and all(lab[W]['all'] for W in (100, 200)) and grow:
        dec = 'beats every competitor, growing with the horizon, not decisive'
    elif not all(lab[W]['safe'] for W in WV):
        dec = 'STOP: not safe at some W (hypotheses only)'
    else:
        dec = 'no long-horizon edge over every competitor'
    if decide:
        log(f'LH decision (LH_criteria.md): {dec}')
    return {'labels': lab, 'grow': grow, 'decision': dec, 'W': out}


def main(argv=None):
    ap = argparse.ArgumentParser()
    ap.add_argument('csv', nargs='?', default='results/env/lh_features.csv')
    ap.add_argument('--reps', type=int, default=10)
    a = ap.parse_args(argv)
    seeds, cls, res = evaluate(pd.read_csv(a.csv), a.reps)
    return report(seeds, cls, res)


if __name__ == '__main__':
    main()
