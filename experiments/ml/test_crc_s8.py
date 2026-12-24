"""Planted tests of crc_s8.py: python -I experiments/ml/test_crc_s8.py. Synthetic stop curves on the S7 segment table relabelled with the S8 seeds; no test wind, no flight file."""
import os
import sys

import numpy as np
import pandas as pd

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import crc_s7 as Z  # noqa: E402
import crc_s8 as Y  # noqa: E402
import s78_eval as S  # noqa: E402
import test_crc_s7 as T7  # noqa: E402   (its planted tests run first)

SEG = T7.SEG.assign(seed=T7.SEG.seed - 94001 + 93201)
SH = (Z.FROZEN_SHA, Y.CRC_SHA, Y.REF_SHA)


def shift(t):
    return t.assign(seed=t.seed - 94001 + 93201)


def published(ref, cal):
    rows = []
    for f in (Y.OURS,) + Y.others(cal):
        fd, r = S.FlyerData(ref, SEG, f), {'seed': SEG.seed, 'flyer': f}
        for W in S.WV:
            i = cal['flyers'][f][f'W{W}']['idx']
            r[f'stop{W}'], r[f'lost{W}'] = np.round(fd.DS[W][:, i], 1), fd.lost[W][:, i].astype(int)
        rows.append(pd.DataFrame(r))
    return pd.concat(rows, ignore_index=True)


def counts(ref, cal):
    return {f: tuple(int(S.FlyerData(ref, SEG, f).lost[W][:, cal['flyers'][f][f'W{W}']['idx']].sum()) for W in S.WV) for f in (Y.OURS,) + Y.others(cal)}


def world(**k):
    ft, ref, cal = T7.world(**k)
    crc = Z.freeze(ft, ref, T7.SEG, cal, T7.flights())[0]          # the scales come from the calibration side only
    ft, ref = shift(ft), shift(ref)
    return ft, ref, cal, crc, shift(T7.flights()).assign(tag='s8'), published(ref, cal)


def fails(fl, ft, ref, tab, cal, sh=SH, lost=None):
    return T7.names_failed(Y.mechanics(fl, ft, ref, tab, SEG, cal, *sh, lost or LOST))


ft, ref, cal, crc, fl, tab = world()
LOST = counts(ref, cal)
assert fails(fl, ft, ref, tab, cal) == []
L, T = Y.judge(ft, ref, SEG, cal, crc, fl)
i, j = cal['flyers']['e2cm5']['W20']['idx'] + 1, crc['flyers']['crc5x_pool']['W20']['idx'] + 1
s = [(t[f'ds20_{k}'] * (t[f'dg20_{k}'] == 0)).sum() for t, k in ((ref[ref.flyer == 'e2cm5'], i), (ft[ft.flyer == 'crc5x_pool'], j))]
assert abs(T[(20, 'crc5x_pool')][0] - s[0] / s[1]) < 1e-12 and T['label'].startswith('AHEAD') and L[-1].endswith(T['label'])
assert T[(20, 's9')]['ours'] == T[(20, 's9')]['ours'] and set(T[(20, 's9')]['rivals']) == set(Z.BUILDS + Y.others(cal))
print('1 clean run ok:', L[-1][:110])
# the other readings
w = world(r_x=130.)
assert Y.judge(w[0], w[1], SEG, w[2], w[3], w[4])[1]['label'].startswith('BEHIND')
assert [Y.reading(q, False)[:5] for q in ((1.02, 1.001, 1.04, 3), (1.02, 0.99, 1.04, 3), (0.97, 0.95, 0.999, 3))] == ['AHEAD', 'LEVEL', 'BEHIN'] and Y.reading((1.2, 1.1, 1.3, 3), True).startswith('WEAK')
f4 = fl.copy()
f4['tilt_max'] = f4.tilt_max.astype(float)
f4.loc[f4.index[(f4.flyer == 'crc5x_pool')][:31], 'tilt_max'] = 2.0
assert Y.judge(ft, ref, SEG, cal, crc, f4)[1]['label'].startswith('WEAK')
print('2 readings AHEAD / LEVEL / BEHIND / WEAK ok')
# tolerance curve: the planted advantage at every width, from tables of the extra widths
def ext(t):
    c = [k for k in t.columns if k.startswith(('ds20_', 'dg20_'))]
    return pd.concat([t[['seed', 'flyer']]] + [t[c].rename(columns=lambda k: k.replace('20_', f'{w}_', 1)).assign(**{f'L{w}': 1.0}) for w in Y.T8.W_NEW], axis=1)


o6 = Y.tolerance(ft, ref, ext(ft), ext(ref), SEG, cal)[1]
assert set(o6) == {10, 20, 30, 40, 50} and all(o6[w]['crc5x_pool'] == o6[20]['crc5x_pool'] for w in (10, 30, 40)) and o6[20]['crc5x_pool'][0] > 1
print('2b tolerance curve ok')
# mechanics
t2, r2 = tab.copy(), ref.copy()
t2.loc[t2.index[5], 'stop20'] += 0.2
assert fails(fl, ft, ref, tab.assign(lost50=1 - tab.lost50), cal) == []           # Section 7.1: the lost column of the table follows another rule and is not compared
one = {**LOST, 'e0cm5_pool': (LOST['e0cm5_pool'][0], LOST['e0cm5_pool'][1] + 1)}
r2.loc[r2.flyer == 'e2cm5', f'ds20_{i}'] += 1.0
cases = [('R', (fl, ft, ref, t2, cal)), ('R', (fl, ft, r2, tab, cal)), ('R', (fl, ft, ref, tab, cal, ('x', *SH[1:]))), ('R', (fl, ft, ref, tab, cal, (SH[0], 'x', SH[2]))), ('R', (fl, ft, ref, tab, cal, (*SH[:2], 'x'))), ('R', (fl, ft, ref, tab, cal, SH, one)), ('C0', (fl.assign(tag='s7'), ft, ref, tab, cal)),
         ('C0', (fl.iloc[1:], ft, ref, tab, cal)), ('L', (T7.edit(fl, 'em_sig_h', 9.0, [900]), ft, ref, tab, cal)), ('E', (fl, T7.edit(ft, 'kd2', 1.0, [3]), ref, tab, cal))]
for n, a in cases:
    assert n in fails(*a), n
print('3 mechanics:', len(cases), 'planted violations caught')
print('test_crc_s8: ALL PASS')
