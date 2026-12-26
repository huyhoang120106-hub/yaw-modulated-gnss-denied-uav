"""DG2 segment list (analysis/staged/env/DG2_criteria.md Section 3): the dev-bank segments NOT flown in any 3D run so far, QC-clean (WQC) and
flyable (rule H), from data/s3_segments.csv + data/s3_qc.csv + data/s3_wind.mat. Metadata and wind only; no flight, no flight result is read.
  python3 -I dg2_segments.py            print the counts and check the committed file
  python3 -I dg2_segments.py --write    write analysis/staged/env/DG2_dev_segments.csv (seed, source, day, class, fold)
"""
import hashlib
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

# 3D flights so far besides S6 / DG: the S5 interim set RN_PRE_SEEDS (5g, includes the 5f seeds 92651 92701 92751). 92775 was flown in the
# interim run of 2026-12-09 and later replaced by 92776 (WQC). SOURCE: experiments/p2/rn_pre_seeds.m
RN_PRE = (92651, 92663, 92675, 92688, 92700, 92701, 92713, 92725, 92738, 92702, 92751, 92763, 92776, 92788, 92800, 92775)
CLASSES = ('light', 'moderate', 'strong')
K_FOLDS = 5                     # CHECK: day-grouped cross-fit folds (director 2026-12-14)
SALT_BASE = 'dg2-fold'          # CHECK: fold = SHA-256 of '<source>|<day>|<salt>' read as an integer, mod 5. If the folds are too uneven the next salt 'dg2-fold-2', ... is tried
FOLD_N = (9, 17)                # CHECK: every fold holds between 9 and 17 of the 64 segments (64 / 5 = 12.8)
MAX_SALTS = 300                 # CHECK: no further search


def fold_of(source, day, salt):
    return int(hashlib.sha256(f'{source}|{day}|{salt}'.encode()).hexdigest(), 16) % K_FOLDS


def eligible(root=ROOT):
    """-> DataFrame of the unseen, QC-accepted, rule-H segments (all classes), and the counts of every exclusion step."""
    import wind_fly as F
    sg = pd.read_csv(os.path.join(root, 'data', 's3_segments.csv'))
    qc = pd.read_csv(os.path.join(root, 'data', 's3_qc.csv'))[['seed', 'qc_ok']]
    m = scipy.io.loadmat(os.path.join(root, 'data', 's3_wind.mat'))
    w, fs = m['segs_cms'].astype(float) / 100.0, float(m['fs'][0, 0])
    sg['H'] = [bool(F.fly_check(w[i], fs)['fly_ok']) for i in range(len(sg))]
    sg = sg.merge(qc, on='seed', validate='one_to_one')
    seen = set(D.S6_SEEDS) | set(RN_PRE)
    cnt = dict(bank=len(sg), qc_rejected=int((sg.qc_ok != 1).sum()), h_rejected_of_qc_ok=int(((sg.qc_ok == 1) & ~sg.H).sum()),
               flown_3d=int(sg.seed.isin(seen).sum()))
    e = sg[(sg.qc_ok == 1) & sg.H & ~sg.seed.isin(seen)].copy()
    cnt['eligible'] = len(e)
    return e.reset_index(drop=True), cnt


def choose_salt(e):
    """First salt in the fixed sequence whose five folds all hold FOLD_N segments. -> (salt, tried list of (salt, fold sizes))."""
    tried = []
    for i in range(MAX_SALTS):
        salt = SALT_BASE if i == 0 else f'{SALT_BASE}-{i + 1}'
        f = np.array([fold_of(s, d, salt) for s, d in zip(e.source.astype(str), e.day.astype(str))])
        c = np.bincount(f, minlength=K_FOLDS)
        tried.append((salt, c.tolist()))
        if FOLD_N[0] <= c.min() and c.max() <= FOLD_N[1]:
            return salt, tried
    raise RuntimeError('no salt met the fold rule')


def build(root=ROOT):
    e, cnt = eligible(root)
    salt, tried = choose_salt(e)
    e['fold'] = [fold_of(s, d, salt) for s, d in zip(e.source.astype(str), e.day.astype(str))]
    out = e[['seed', 'source', 'day', 'class', 'fold']].sort_values('seed').reset_index(drop=True)
    return out, cnt, salt, tried


if __name__ == '__main__':
    out, cnt, salt, tried = build()
    print('counts', cnt)
    print('salts tried', len(tried), 'used', salt, tried[-1])
    print('class', out['class'].value_counts().to_dict(), 'fold', out.fold.value_counts().sort_index().to_dict(), 'days', out.groupby(['source', 'day']).ngroups)
    print(pd.crosstab(out['class'], out.fold))
    path = os.path.join(ROOT, 'analysis', 'staged', 'env', 'DG2_dev_segments.csv')
    if '--write' in sys.argv:
        out.to_csv(path, index=False)
        print('written', path)
    elif os.path.exists(path):
        print('committed file equals the rebuild:', pd.read_csv(path).astype(str).equals(out.astype(str)))
