"""WQC on the dev segments (analysis/staged/env/WQC_criteria.md): clean data/s3_wind.mat, add qc columns to
data/s3_qc.csv (QC columns per seed; s3_segments.csv unchanged), keep the uncleaned file as data/s3_wind_raw.mat, evaluate gates G1-G3 and print the interim set
(rn_pre) under the extended replacement rule. Idempotent: always starts from data/s3_wind_raw.mat once it exists.
Usage: python3 experiments/wd/s3_qc_apply.py <repo data dir>
"""
import csv
import os
import shutil
import sys

import numpy as np
import scipy.io

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import wind_qc as Q  # noqa: E402

FAULT25 = (92753, 92759, 92775, 92787)      # CHECK: G1, the segments with values at exactly 25.00 m/s
G2_MAX = 30.0                               # CHECK: G2 [m/s]
G3_MEAN = 0.1                               # CHECK: G3 [m/s]
G3_SIG = 0.10                               # CHECK: G3 relative
USER_REJECT = (92772,)    # CHECK: G3 FAIL (one 199.6 m/s fault sample); the user rejected it 2026-12-14 (WQC.md)
RN_PRE_OLD = [92651, 92663, 92675, 92688, 92700, 92701, 92713, 92725, 92738, 92702, 92751, 92763, 92775, 92788, 92800]


def main(dd):
    raw = os.path.join(dd, 's3_wind_raw.mat')
    cur = os.path.join(dd, 's3_wind.mat')
    if not os.path.exists(raw):
        shutil.copyfile(cur, raw)
    M = scipy.io.loadmat(raw)
    segs = M['segs_cms']
    fs = float(np.ravel(M['fs'])[0])
    rows = list(csv.DictReader(open(os.path.join(dd, 's3_segments.csv'))))
    keys = [k for k in rows[0].keys() if not k.startswith('qc_')]
    out = segs.copy()
    rep = []
    g1 = g2 = g3 = True
    for r in rows:
        i = int(r['row']) - 1
        w = segs[i].astype(float)/100.0
        c, info = Q.qc_segment(w, fs)
        out[i] = np.round(c*100).astype(segs.dtype)
        r['qc_stuck'] = '%.6f' % info['stuck']
        r['qc_spike'] = '%.6f' % info['spike']
        r['qc_ok'] = int(info['ok'])
        h0, h1 = np.hypot(w[0], w[1]), np.hypot(c[0], c[1])
        dm = abs(h1.mean() - h0.mean())
        ds = abs(h1.std()/h0.std() - 1)
        sd = int(r['seed'])
        if sd in FAULT25 and info['ok'] and (np.any(np.isclose(np.abs(c[:2]), 25.0, atol=0.005)) or
                                            Q.stuck_mask(np.round(c[0]*100)).any()):
            g1 = False
        if info['ok'] and h1.max() > G2_MAX:
            g2 = False
            print('G2: seed %d keeps %.1f m/s' % (sd, h1.max()))
        if info['ok'] and (dm > G3_MEAN or ds > G3_SIG):
            g3 = False
            print('G3: seed %d mean change %.3f m/s, sigma change %.3f' % (sd, dm, ds))
        if sd in USER_REJECT:            # after the gates: G3 is reported on the segment as cleaned
            info = dict(info, ok=False)
            r['qc_ok'] = 0
        rep.append((sd, r['source'], r['class'], info, h0.max(), h1.max(), dm, ds))
    scipy.io.savemat(cur, {'segs_cms': out, 'fs': fs, 'components': 'north east down (toward)',
                           'qc': 'WQC_criteria.md (wind_qc.py); uncleaned: s3_wind_raw.mat'}, do_compression=True)
    # QC columns go to their own file: the 11-column s3_segments.csv is parsed with a fixed format by
    # p3n_seg_table / s3_cells / qs_diag / wl_truth_law, so it is left unchanged.
    with open(os.path.join(dd, 's3_qc.csv'), 'w', newline='') as f:
        wr = csv.writer(f)
        wr.writerow(['seed', 'qc_stuck', 'qc_spike', 'qc_ok'])
        for r in rows:
            wr.writerow([r['seed'], r['qc_stuck'], r['qc_spike'], r['qc_ok']])
    # report
    for src in sorted(set(r['source'] for r in rows)):
        for cl in ('light', 'moderate', 'strong'):
            sel = [x for x in rep if x[1] == src and x[2] == cl]
            if sel:
                print('%-18s %-8s n %2d  rejected %d  median spike %.5f  max spike %.5f  max stuck %.5f' % (
                    src, cl, len(sel), sum(not x[3]['ok'] for x in sel), np.median([x[3]['spike'] for x in sel]),
                    max(x[3]['spike'] for x in sel), max(x[3]['stuck'] for x in sel)))
    rej = [x for x in rep if not x[3]['ok']]
    print('rejected: %s' % ', '.join('%d (%s, stuck %.4f, spike %.4f)' % (x[0], x[1], x[3]['stuck'], x[3]['spike'])
                                     for x in rej))
    print('largest change on accepted: mean %.3f m/s, sigma %.3f' % (
        max(x[6] for x in rep if x[3]['ok']), max(x[7] for x in rep if x[3]['ok'])))
    print('G1 %s  G2 %s  G3 %s' % tuple('PASS' if g else 'FAIL' for g in (g1, g2, g3)))
    # interim set: replace a rejected seed by the next seed of its class (wrapping) passing WQC on a day not taken
    by_seed = {int(r['seed']): r for r in rows}
    new = list(RN_PRE_OLD)
    for k, sd in enumerate(RN_PRE_OLD):
        if int(by_seed[sd]['qc_ok']):
            continue
        cl = by_seed[sd]['class']
        cls = sorted(s for s, r in by_seed.items() if r['class'] == cl)
        taken = {(by_seed[s]['source'], by_seed[s]['day']) for s in new if s != sd}
        j = cls.index(sd)
        for m in range(1, len(cls)):
            c = cls[(j + m) % len(cls)]
            if int(by_seed[c]['qc_ok']) and (by_seed[c]['source'], by_seed[c]['day']) not in taken and c not in new:
                new[k] = c
                break
    print('rn_pre: %s' % ' '.join(str(s) for s in new))


if __name__ == '__main__':
    main(sys.argv[1])
