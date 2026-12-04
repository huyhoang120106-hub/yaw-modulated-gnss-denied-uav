"""Stage RN (analysis/staged/env/RN_criteria.md): every flyer re-flown on the fixed base (PX4's drag-measurement noise).
From lh_features_rn.csv (`env_matlab_run('summaryrn')`, distances from the final entry). Rules fixed before the run:
  per candidate ours c in CANDS: SAFE (fair danger <= 8 % at every W), ALL (W 100 and 200: LH's rule), DECISIVE (LH)
  HONEST(f)  rho(60) in [0.67, 1.5] in >= 2 of 3 classes, for every flyer (logged; the base fix's own check)
  CLAIM      strong wind, W 100 and 200: e2k1 / e2k8 CI lower > 1 (does the claimed drag uncertainty still matter)
  OWN-SHORT  e2k1 / e2c CI lower > 1 at W 100 and 200, strong: a set 1 % beats the filter's own claim -> the own claim
             is wrong; the fix is in how it is estimated, never a set value (revision 2)
  BR         e2bc / e2c >= 1.10 with CI lower > 1 at W 100 and 200, all and strong (non-entries count as failures)
  OURS       among the candidates (no set value: e2c, e2bc, e2cm, e2cm20) that are SAFE and ALL, the one with the largest
             smallest fair ratio at W 200; frozen for S7 (none: STOP, to the user). SUPERSEDED by revision 7 (e2cm frozen)
  KM         e2cm / e2c60 CI lower > 1 at W 200, all (revision 3: the honest claim form beats Schmidt at the same 60 m
             figure-eight, i.e. the gain is the filter's, not only the mission's)
  LAW        e2cm / e0cm CI lower > 1 at W 200, all (revision 4: E2's law against the same system without it: same
             mission, calibration, claim and noise awareness). OURS needs LAW; without it: STOP (the win is not E2's)
  METHOD     e2o against EVERY competitor on the SAME mission (NM), LH's ALL rule at W 100 and 200 (revision 4; logged
             and reported: our estimator alone under the competitors' own conditions)
Revision 5 / 5b (the user 2026-12-04: "cho cách thuật toán kia chạy rộng ra", "sao ko cho nó quay đầu"): the
  competitors and E2 v2 also fly OUR path, the 60 m figure-eight with its heading changes, each with its own calibration
  (lh_features_rnw.csv, files rnw_*; flyers renamed <f>60 here). Every rule against "every competitor"
  (OURS's ALL and smallest fair ratio) now runs against all TEN competitor flights (5 on NM + the same 5 at 60 m): the
  competitor keeps its better mission, per W, as the smallest ratio picks it.
  METHOD60   e2o60 against every competitor on our path, LH's ALL rule at W 100 and 200 (logged and reported)
  WIDE(f)    f60 / f, paired HL per W (logged: what our path gives each flyer)
Revision 9 (2026-12-04, the user: "Kiểm cả hai"): LAW tests what E2 claims, the drone KNOWING how far it can go:
  LAW-SAFE   the own-bound stop (each flyer stops where its own 95 % bound reaches W/2, as shipped; a stop beyond the
             true exit counts 0): e2cm / e0cm mean safe distance, day bootstrap, CI lower > 1 at W 200, all classes,
             AND e2cm's own-bound danger <= 10 % (lh_eval.DANGER_OWN)
  LAW-ACC    L*: e2cm / e0cm paired HL at W 200, all, CI UPPER > 1 (not significantly worse in accuracy)
  LAW = LAW-SAFE and LAW-ACC (replaces revision 4's L*-only LAW; OURS still needs LAW). Both parts logged.
Revision 10 (2026-12-04, the user: "Bay cả hai giá trị"): E0's mean-wind random walk q was an unsourced 0.01; PX4's
  default EKF2_WIND_NSD is 0.05. e0p (NM and our path) and e0cm also fly with q 0.05 (lh_features_rnq.csv,
  lh_features_rnqw.csv; flyers e0pq5, e0p60q5, e0cmq5). Each competitor keeps its better q (both in COMP_ALL, METHOD's
  and METHOD60's sets); LAW (both parts) must hold against e0cm AND e0cmq5.
Revision 7 (2026-12-04, the user: "Cả 4"):
  OURS is frozen to e2cm BEFORE any RN result: OURS = e2cm if SAFE, ALL and LAW, else STOP (to the user). The other
  candidates are logged as ablation only (no pick of the best on dev).
  The noise-adaptive competitors (iaer, iaert, vb, vbt) also fly our path with memory x 0.5 and x 2 (files rnt05_* /
  rnt2_*, lh_features_rnt05.csv / _rnt2.csv; flyers renamed <f>60m05 / <f>60m2): every competitor keeps its best of
  all its flights (path and memory), chosen on these dev segments as ours was.
Revision 6 (2026-12-04, statistics): the 150 segments come from 88 wind days (data/s3_segments.csv, source + day; one
  day gives 11). Every CI (paired HL and the fair-ratio bootstrap) draws whole days, and the stop calibration's folds
  keep a day's segments together (StratifiedGroupKFold): no day in both training and test.
Ablation (logged): E2 v2 -> E2 YC -> + BR, paired HL per class and W; set claims 1 / 8 % as reference points;
  revision 3: the 2 x 2 claim form (Schmidt / KM) x figure-eight half width (20 / 60 m): e2c, e2c60, e2cm20, e2cm."""
import os
import sys

import numpy as np
import pandas as pd

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import lh_eval  # noqa: E402
from ap_predict import COMP, boot_ratio  # noqa: E402
from br_eval import pair  # noqa: E402

COMP60 = [f + '60' for f in COMP]   # revision 5: the competitors on our path (60 m figure-eight, heading changes)
ADAPT = ['iaer', 'iaert', 'vb', 'vbt']   # revision 7: the competitors with a memory to tune
EXTRA_SETS = {'rnw': ('60', COMP + ['e2o']), 'rnt05': ('60m05', ADAPT), 'rnt2': ('60m2', ADAPT),
              'rnq': ('q5', ['e0p', 'e0cm']), 'rnqw': ('60q5', ['e0p'])}   # file set: (suffix, flyers); rnq*: revision 10
COMP_NM = COMP + ['e0pq5']          # revision 10: e0p also at PX4's q (each keeps its better q)
COMP60_ALL = COMP60 + ['e0p60q5']
COMP_ALL = COMP_NM + COMP60_ALL + [f + s for s in ('60m05', '60m2') for f in ADAPT]
E0CM = ['e0cm', 'e0cmq5']           # revision 10: LAW must hold against both
FROZEN = 'e2cm'                     # revision 7: OURS, fixed before any RN result

CANDS = ['e2c', 'e2bc', 'e2cm', 'e2cm20']       # revision 2: only flyers with no set value; revision 3: + e2cm, e2cm20
NAMES = {'e2o': 'E2 v2', 'e2c': 'E2 YC', 'e2k1': 'E2 YC claim 1 %', 'e2k8': 'E2 YC claim 8 %', 'e2bc': 'E2 YC + BR',
         'e2cm': 'E2 YC KM 60 m', 'e2c60': 'E2 YC 60 m', 'e2cm20': 'E2 YC KM', 'e0cm': 'E0 on our mission (ablation)',
         'e2o60': 'E2 v2 60 m', 'e0cmq5': 'E0 on our mission, PX4 wind q (ablation)'}
RHO_LO, RHO_HI = 0.67, 1.5      # CHECK: as V3's G-honest
NEES_MEDIAN_2DOF = 1.386        # SOURCE: median of chi-square with 2 degrees of freedom
DANGER_FAIR = 0.08              # CHECK: as LH
BR_GAIN = 1.10                  # CHECK: as BR_criteria
CHAIN = (('e2c', 'e2o'), ('e2bc', 'e2c'), ('e2k1', 'e2c'), ('e2k8', 'e2c'),
         ('e2c60', 'e2c'), ('e2cm20', 'e2c'), ('e2cm', 'e2c60'), ('e2cm', 'e2cm20'), ('e2cm', 'e2c'),
         ('e2cm', 'e0cm'), ('e2o', 'e0p'),   # revision 4: E2's law alone (our mission), and on the competitors' mission
         ('e2c60', 'e2o60'), ('e0cm', 'e0p60'),   # revision 6: our calibration + claim on our path, for E2 and for E0
         ('e2cm', 'e0cmq5'), ('e0cmq5', 'e0cm'), ('e0pq5', 'e0p'), ('e0p60q5', 'e0p60'))   # revision 10: PX4's wind q
EXTRA = ['e2k1', 'e2k8', 'e2c60', 'e0cm', 'e0cmq5']


def rho(d, f):
    cls = d.drop_duplicates('seed').set_index('seed').cls
    return [np.nanmedian(d[(d.flyer == f) & d.seed.map(cls).eq(c)].nees60.to_numpy(float)) / NEES_MEDIAN_2DOF
            for c in ('light', 'moderate', 'strong')]


def day_groups(path=None):
    """seed -> wind day ('<source>_<day>') from data/s3_segments.csv (revision 6)."""
    path = path or os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'data', 's3_segments.csv')
    t = pd.read_csv(path)
    return dict(zip(t.seed.astype(int), t.source.astype(str) + '_' + t.day.astype(str)))


def load(csv):
    """RN's table and the tables of revisions 5 / 7 (lh_features_<set>.csv next to it, flyers renamed <f><suffix>),
    stacked."""
    ds = [pd.read_csv(csv)]
    for st, (suf, fl) in EXTRA_SETS.items():
        f = os.path.join(os.path.dirname(csv), f'lh_features_{st}.csv')
        dw = pd.read_csv(f)
        assert set(dw.flyer) <= set(fl), f'unexpected flyers in {f}: {sorted(set(dw.flyer))}'
        dw['flyer'] = dw.flyer + suf
        assert not set(dw.flyer) & set(pd.concat(ds).flyer), f'a {st} flyer name is already taken'
        ds.append(dw)
    return pd.concat(ds, ignore_index=True)


def main(csv='results/env/lh_features_rn.csv', reps=10, log=print):
    d = load(csv)
    G = day_groups()
    assert set(d.seed.astype(int)) <= set(G), 'segments without a wind day in data/s3_segments.csv'
    log(f'{d.seed.nunique()} segments from {len({G[s] for s in d.seed.astype(int)})} wind days (CIs and folds by day)')
    miss = [f for f in COMP_ALL + ['e2o', 'e2o60'] + CANDS + EXTRA if not (d.flyer == f).any()]   # COMP_ALL has e0pq5, e0p60q5
    assert not miss and 'nees60' in d, f'missing flyers {miss} or nees60: run summaryrn'
    if 'dref' in d:
        assert d.dref.nunique() == 1, 'rows with different distance references'
    log('rho(60) light / moderate / strong, HONEST:')
    for f in COMP_ALL + ['e2o', 'e2o60'] + CANDS + EXTRA:
        r = rho(d, f)
        log(f'  {f:6s}: {r[0]:.2f} / {r[1]:.2f} / {r[2]:.2f}  {sum(RHO_LO <= x <= RHO_HI for x in r) >= 2}')
    log('\nAblation (paired HL of L*, CI; n, dropped, censored):')
    for W in (100, 200):
        for c in (None, 'strong'):
            log(f'  W {W} {c or "all":6s}: ' + '; '.join(
                f'{a}/{b} {v[0]:.2f} [{v[1]:.2f}, {v[2]:.2f}] ({n})'
                for (a, b) in CHAIN for v, n in [pair(d, a, b, W, c, fail_missing=True, groups=G)]))
    log('\nWIDE (f60 / f: our path, 60 m figure-eight with heading changes, against NM; paired HL of L*, CI; n):')
    for W in (100, 200):
        log(f'  W {W}: ' + '; '.join(f'{f} {v[0]:.2f} [{v[1]:.2f}, {v[2]:.2f}] ({n})'
                                     for f in COMP + ['e2o'] for v, n in [pair(d, f + '60', f, W, None, fail_missing=True, groups=G)]))
    claim = all(pair(d, 'e2k1', 'e2k8', W, 'strong', groups=G)[0][1] > 1 for W in (100, 200))
    short = all(pair(d, 'e2k1', 'e2c', W, 'strong', groups=G)[0][1] > 1 for W in (100, 200))
    br = all(v[0] >= BR_GAIN and v[1] > 1 for W in (100, 200) for c in (None, 'strong')
             for v in [pair(d, 'e2bc', 'e2c', W, c, fail_missing=True, groups=G)[0]])
    km = pair(d, 'e2cm', 'e2c60', 200, None, fail_missing=True, groups=G)[0][1] > 1
    # revision 9: LAW = LAW-SAFE (own-bound stop, as shipped) and LAW-ACC (L* not significantly worse);
    # revision 10: against both e0cm (q 0.01) and e0cmq5 (PX4's q 0.05)
    seeds, cl, res = lh_eval.evaluate(d, reps=reps, ours='e2cm', comp=E0CM, groups=G)
    gl = np.array([G[s] for s in seeds])
    ow = res[('e2cm', 200)]['acc']['own']
    lv = {}
    for b in E0CM:
        acc_v = pair(d, 'e2cm', b, 200, None, fail_missing=True, groups=G)[0]
        oc = res[(b, 200)]['acc']['own']
        safe_v = boot_ratio(np.maximum(ow['S'], 1e-9), np.maximum(oc['S'], 1e-9), groups=gl)
        lv[b] = {'acc_v': acc_v, 'acc': acc_v[2] > 1, 'safe_v': safe_v, 'danger': oc['g'].mean(),
                 'safe': safe_v[1] > 1 and ow['g'].mean() <= lh_eval.DANGER_OWN}
    law = all(v['safe'] and v['acc'] for v in lv.values())
    seeds, cl, res = lh_eval.evaluate(d, reps=reps, ours='e2o', comp=COMP_NM, groups=G)
    out = lh_eval.report(seeds, cl, res, log=log, ours='e2o', name=NAMES['e2o'] + ' (METHOD: same mission)', decide=False,
                         comp=COMP_NM, groups=G)
    method = out['labels'][100]['all'] and out['labels'][200]['all']
    seeds, cl, res = lh_eval.evaluate(d, reps=reps, ours='e2o60', comp=COMP60_ALL, groups=G)
    out = lh_eval.report(seeds, cl, res, log=log, ours='e2o60', name=NAMES['e2o60'] + ' (METHOD60: our path)',
                         decide=False, comp=COMP60_ALL, groups=G)
    method60 = out['labels'][100]['all'] and out['labels'][200]['all']
    lab = {}
    for c in CANDS:
        seeds, cl, res = lh_eval.evaluate(d, reps=reps, ours=c, comp=COMP_ALL, groups=G)
        out = lh_eval.report(seeds, cl, res, log=log, ours=c, name=NAMES[c], decide=False, comp=COMP_ALL, groups=G)
        safe = all(res[(c, W)]['acc'][res[(c, W)]['fair']]['g'].mean() <= DANGER_FAIR for W in lh_eval.WV)
        alll = out['labels'][100]['all'] and out['labels'][200]['all']
        lab[c] = {'safe': safe, 'all': alll, 'decisive': out['labels'][200]['decisive'],
                  'w200': out['W'][200]['fair_min'][1][0]}
    log('\nCandidates: ' + '; '.join(f'{c} SAFE {v["safe"]} ALL {v["all"]} DECISIVE(W200) {v["decisive"]} '
                                     f'smallest fair ratio W200 {v["w200"]:.2f}' for c, v in lab.items()))
    # revision 7: OURS frozen to e2cm (no pick among the candidates); revision 4: it needs LAW
    ours = FROZEN if lab[FROZEN]['safe'] and lab[FROZEN]['all'] and law else None
    log(f'CLAIM (e2k1 / e2k8, strong, W 100 and 200 CI lower > 1): {claim}; BR (e2bc / e2c >= {BR_GAIN}): {br}')
    log(f'KM (e2cm / e2c60, W 200, all, CI lower > 1; the claim form, not only the 60 m mission): {km}')
    for b, v in lv.items():
        log(f'LAW-SAFE vs {b} (own-bound stop, e2cm / {b} {v["safe_v"][0]:.2f} [{v["safe_v"][1]:.2f}, {v["safe_v"][2]:.2f}], '
            f'danger e2cm {100 * ow["g"].mean():.1f} % / {b} {100 * v["danger"]:.1f} %): {v["safe"]}; LAW-ACC (L* e2cm / {b} '
            f'{v["acc_v"][0]:.2f} [{v["acc_v"][1]:.2f}, {v["acc_v"][2]:.2f}], CI upper > 1): {v["acc"]}')
    log(f'LAW (E2\'s law against the same system without it, both E0 wind q, W 200, all; revisions 9, 10): {law}')
    log(f'METHOD (e2o beats every competitor on their own mission, W 100 and 200): {method}')
    log(f'METHOD60 (e2o60 beats every competitor on our path, W 100 and 200): {method60}')
    log(f'OWN-SHORT (a set 1 % beats the own claim, strong, W 100 and 200): {short}'
        + (' -> the own claim is wrong: fix its estimation (no set value)' if short else ''))
    log(f'RN decision (RN_criteria.md): ' + (f'OURS = {ours} ({NAMES[ours]}), frozen for S7' if ours else
                                            f'STOP: {FROZEN} not both safe and ahead of every competitor flight, or '
                                            'LAW false (the win is not E2\'s law); to the user'))
    return ours, lab, claim, br, short, km, law, method, method60


if __name__ == '__main__':
    main(*sys.argv[1:])
