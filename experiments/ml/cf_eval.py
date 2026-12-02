"""Stage CF (analysis/staged/env/CF_criteria.md): which calibration variant is right more often AND covers its error.
From cf_refit.csv (CF_REFIT). Per class: error e = larger axis |calibrated / true - 1| at 5 m/s, claim s = larger
axis sig_rel, coverage = share with e <= 2 s. Rules fixed before the data:
  C-acc     strong: share e > 15 % <= half of V0's and <= 0.15
  C-keep    no class's median e worse than V0's by more than 0.02
  C-honest  coverage >= 0.90 in every class
  C-useful  strong: median s <= 0.10
Choice: among the passing, the smallest strong median e; tie within 0.01 -> the simpler (ORDER). None: STOP."""
import sys

import numpy as np
import pandas as pd

E_BAD = 0.15        # CHECK: CF_criteria C-acc
BAD_MAX = 0.15      # CHECK: C-acc
KEEP = 0.02         # CHECK: C-keep
COVER = 0.90        # CHECK: C-honest
COVER_K = 2.0       # CHECK: e <= 2 s
USEFUL = 0.10       # CHECK: C-useful
TIE = 0.01          # CHECK: the choice's tie
ORDER = ['V7', 'V6', 'V2', 'V1', 'V3', 'V4', 'V5']   # simpler first (CF_criteria.md, revision 3)
CLS = ('light', 'moderate', 'strong')


def table(d):
    d = d.copy()
    d['e'] = np.maximum(abs(d.rx5 - 1), abs(d.ry5 - 1))
    d['s'] = np.maximum(d.sx, d.sy)
    d.loc[d.ok == 0, 'e'] = np.inf          # a failed fit counts as off and uncovered
    d.loc[d.ok == 0, 's'] = 0.0
    out = {}
    for (v, c), g in d.groupby(['variant', 'cls']):
        out[(v, c)] = {'n': len(g), 'med_e': float(np.median(g.e)), 'bad': float((g.e > E_BAD).mean()),
                       'bad30': float((g.e > 0.30).mean()), 'med_s': float(np.median(g.s)),
                       'cover': float((g.e <= COVER_K * g.s).mean()),
                       'corr': float(np.corrcoef(np.minimum(g.e, 9), np.minimum(g.s, 9))[0, 1]) if len(g) > 2 else np.nan}
    return out


def main(csv='results/env/cf_refit.csv', log=print):
    d = pd.read_csv(csv)
    assert 'V0' in set(d.variant), 'V0 missing'
    T = table(d)
    vs = [v for v in ['V0'] + ORDER + sorted(set(d.variant) - set(ORDER) - {'V0'}) if (v, 'strong') in T]
    log('variant | class | n | median e | share e>15% | e>30% | median claim | coverage (e<=2s) | corr(e, s)')
    for v in vs:
        for c in CLS:
            t = T.get((v, c))
            if t:
                log(f'{v:8s} | {c:8s} | {t["n"]:3d} | {t["med_e"]:.3f} | {t["bad"]:.2f} | {t["bad30"]:.2f} | '
                    f'{t["med_s"]:.3f} | {t["cover"]:.2f} | {t["corr"]:.2f}')
    b0 = T[('V0', 'strong')]['bad']
    res = {}
    for v in ORDER:
        if (v, 'strong') not in T:
            continue
        acc = T[(v, 'strong')]['bad'] <= min(b0 / 2, BAD_MAX)
        keep = all(T[(v, c)]['med_e'] <= T[('V0', c)]['med_e'] + KEEP for c in CLS)
        hon = all(T[(v, c)]['cover'] >= COVER for c in CLS)
        use = T[(v, 'strong')]['med_s'] <= USEFUL
        res[v] = {'acc': acc, 'keep': keep, 'honest': hon, 'useful': use, 'pass': acc and keep and hon and use}
        log(f'{v}: C-acc {acc} C-keep {keep} C-honest {hon} C-useful {use} -> {"PASS" if res[v]["pass"] else "fail"}')
    ok = [v for v in ORDER if v in res and res[v]['pass']]
    choice = None
    if ok:
        best = min(T[(v, 'strong')]['med_e'] for v in ok)
        choice = next(v for v in ok if T[(v, 'strong')]['med_e'] <= best + TIE)
    claim_only = [v for v in res if res[v]['honest'] and res[v]['useful'] and not res[v]['acc']]
    log('CF decision (CF_criteria.md): ' + (f'{choice} -> flyer e2cx' if choice else 'STOP: no variant passes; to the user')
        + (f'; claim-only passes (logged): {claim_only}' if claim_only else ''))
    return choice, res, T


if __name__ == '__main__':
    main(*sys.argv[1:])
