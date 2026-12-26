"""V5 segment list (analysis/staged/env/V5_criteria.md Section 3): EVERY dev-bank segment (data/s3_segments.csv, seeds 92651-92800) that is
QC-accepted (data/s3_qc.csv, qc_ok = 1) and flyable (rule H, experiments/wd/wind_fly.fly_check on data/s3_wind.mat, as S6 / DG2). Metadata and wind
only; no flight, no flight result is read. Unlike DG2, segments already flown in 3D are KEPT (the V5 gate needs the old and the new flyer on the same
segments); the column `prior3d` says which earlier 3D run flew each one.
  python3 -I v5_segments.py            print the counts and check the committed file
  python3 -I v5_segments.py --write    write analysis/staged/env/V5_dev_segments.csv (seed, source, day, class, fold, prior3d, smoke)
"""
import hashlib
import math
import os
import sys

import numpy as np
import pandas as pd
import scipy.io

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(ROOT, 'experiments', 'wd'))
import dg_eval as D  # noqa: E402  (S6_SEEDS)

# 3D flights so far (SOURCE: experiments/p2/rn_pre_seeds.m, s6_seeds.m, dg2_seeds.m): the S5 interim set, the 60 S6 / DG seeds, the 64 DG2 seeds.
RN_PRE = (92651, 92663, 92675, 92688, 92700, 92701, 92713, 92725, 92738, 92702, 92751, 92763, 92776, 92788, 92800)   # 92775 (replaced) is QC-rejected: not in the bank set
SMOKE = (92663, 92713)           # the two Octave smoke flights of E2v5_design.md Section 10 that lie inside the V5 set (92765 is rule-H unflyable: not in the set)
K_FOLDS = 2                      # CHECK: day-grouped cross-fit folds ("two halves", as DG; V5 brief 2026-12-21)
SALT_BASE = 'v5-fold'            # CHECK: fold = SHA-256 of '<source>|<day>|<salt>' read as an integer, mod K_FOLDS; if the folds are too uneven the next salt 'v5-fold-2', ... is tried
FOLD_SHARE = (0.8, 1.2)          # CHECK: every fold holds between 0.8 n / K and 1.2 n / K of the n segments (the DG2 rule was 0.70-1.33; two halves are held tighter)
MAX_SALTS = 300                  # CHECK: no further search


def fold_bounds(n, k=K_FOLDS):
    return math.ceil(FOLD_SHARE[0] * n / k - 1e-9), math.floor(FOLD_SHARE[1] * n / k + 1e-9)


def fold_of(source, day, salt, k=K_FOLDS):
    return int(hashlib.sha256(f'{source}|{day}|{salt}'.encode()).hexdigest(), 16) % k


def eligible(root=ROOT):
    """-> DataFrame of the QC-accepted, rule-H segments (all classes, flown in 3D or not) and the counts of every exclusion step."""
    import wind_fly as F
    sg = pd.read_csv(os.path.join(root, 'data', 's3_segments.csv'))
    qc = pd.read_csv(os.path.join(root, 'data', 's3_qc.csv'))[['seed', 'qc_ok']]
    m = scipy.io.loadmat(os.path.join(root, 'data', 's3_wind.mat'))
    w, fs = m['segs_cms'].astype(float) / 100.0, float(m['fs'][0, 0])
    sg['H'] = [bool(F.fly_check(w[i], fs)['fly_ok']) for i in range(len(sg))]
    sg = sg.merge(qc, on='seed', validate='one_to_one')
    cnt = dict(bank=len(sg), qc_rejected=int((sg.qc_ok != 1).sum()), h_rejected_of_qc_ok=int(((sg.qc_ok == 1) & ~sg.H).sum()))
    e = sg[(sg.qc_ok == 1) & sg.H].copy()
    cnt['eligible'] = len(e)
    return e.reset_index(drop=True), cnt


def prior3d(seed):
    """The earlier 3D run that flew the segment: dg2 (64 segments, e2cm3 / e0cm3 / e2cm2 / competitors / PX4), s6dg (60: S6 and DG, e2cm / e2cm2 flyers), rn_pre (15: S5 interim)."""
    import dg2_eval as E2
    if seed in E2.DG2_SEEDS:
        return 'dg2'
    if seed in D.S6_SEEDS:
        return 's6dg'
    if seed in RN_PRE:
        return 'rn_pre'
    return 'none'


def choose_salt(e):
    """First salt in the fixed sequence whose K folds all hold between fold_bounds(n) segments. -> (salt, tried list of (salt, fold sizes))."""
    lo, hi = fold_bounds(len(e))
    tried = []
    for i in range(MAX_SALTS):
        salt = SALT_BASE if i == 0 else f'{SALT_BASE}-{i + 1}'
        f = np.array([fold_of(s, d, salt) for s, d in zip(e.source.astype(str), e.day.astype(str))])
        c = np.bincount(f, minlength=K_FOLDS)
        tried.append((salt, c.tolist()))
        if lo <= c.min() and c.max() <= hi:
            return salt, tried
    raise RuntimeError('no salt met the fold rule')


def build(root=ROOT):
    e, cnt = eligible(root)
    salt, tried = choose_salt(e)
    e['fold'] = [fold_of(s, d, salt) for s, d in zip(e.source.astype(str), e.day.astype(str))]
    e['prior3d'] = [prior3d(int(s)) for s in e.seed]
    e['smoke'] = [int(int(s) in SMOKE) for s in e.seed]
    out = e[['seed', 'source', 'day', 'class', 'fold', 'prior3d', 'smoke']].sort_values('seed').reset_index(drop=True)
    return out, cnt, salt, tried


if __name__ == '__main__':
    out, cnt, salt, tried = build()
    print('counts', cnt)
    print('fold bounds', fold_bounds(len(out)), 'salts tried', len(tried), 'used', salt, tried[-1])
    print('class', out['class'].value_counts().to_dict(), 'fold', out.fold.value_counts().sort_index().to_dict(), 'days', out.groupby(['source', 'day']).ngroups)
    print('prior3d', out.prior3d.value_counts().to_dict(), 'smoke', out.smoke.sum())
    print(pd.crosstab(out['class'], out.fold))
    path = os.path.join(ROOT, 'analysis', 'staged', 'env', 'V5_dev_segments.csv')
    if '--write' in sys.argv:
        out.to_csv(path, index=False)
        print('written', path)
    elif os.path.exists(path):
        print('committed file equals the rebuild:', pd.read_csv(path).astype(str).equals(out.astype(str)))
