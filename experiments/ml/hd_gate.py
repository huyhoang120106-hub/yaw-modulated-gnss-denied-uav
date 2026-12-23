"""Dev gate of the repaired PX4 rival e0p_def_hd (S78_criteria.md Section 19b): mechanics only, no distance is computed or printed.
  python3 -I hd_gate.py --mats DIR                 files fc_e0p_def_hd_<seed>.mat of the 139 dev segments (experiments/p2/v5_seeds.m)
  python3 -I hd_gate.py --selftest"""
import argparse
import glob
import os
import re
import sys
import tempfile

import numpy as np
import scipy.io as sio

HERE = os.path.dirname(os.path.abspath(__file__))
FLYER = 'e0p_def_hd'
MAX_RESET_FLIGHTS = 7      # CHECK: 5 % of 139 flights may have a heading reset with GNSS on
MAX_ERR = 10.0             # CHECK: m, position error with GNSS on, from 20 s after the regain to the entry
MAX_TILT = 60.0            # CHECK: deg, true tilt between the first loss and the entry


def seeds():
    s = open(os.path.join(HERE, '..', 'p2', 'v5_seeds.m')).read()
    return sorted(int(x) for x in re.findall(r'\b92\d{3}\b', s[s.index('s = ['):]))


def read(f):
    r = sio.loadmat(f, squeeze_me=True, struct_as_record=False, variable_names=['r'])['r']
    d = dict(entered=bool(r.entered), out=bool(r.out), resets=int(r.hd.n_reset_g), fused=int(r.hd.n_fused), rej=int(r.hd.n_rej), err=np.nan, tilt=np.nan)
    if d['entered']:
        t = np.atleast_1d(r.env.t) + r.t_loss
        e = r.events
        g = (t > e.t_regain + 20) & (t < e.t_entry)
        d['err'] = float(np.hypot(r.env.ev[2], r.env.ev[3])[g].max())
        d['tilt'] = float(np.degrees(np.atleast_1d(r.env.tilt)[t < e.t_entry].max()))
    return d


def gate(d, want):
    L, ok = [], True
    miss = sorted(set(want) - set(d))
    bad = {k: [s for s in sorted(d) if c(d[s])] for k, c in (('not entered', lambda r: not r['entered']), ('error with GNSS', lambda r: r['entered'] and not r['err'] <= MAX_ERR),
                                                             ('tilt', lambda r: r['entered'] and not r['tilt'] <= MAX_TILT), ('reset', lambda r: r['resets'] > 0))}
    for n, v, lim in (('H1 files missing', miss, 0), ('H2 not entered (every flyer of fc entered all 139)', bad['not entered'], 0), (f'H3 position error with GNSS above {MAX_ERR:.0f} m', bad['error with GNSS'], 0),
                      (f'H4 true tilt before the entry above {MAX_TILT:.0f} deg', bad['tilt'], 0), ('H5 flights with a heading reset while GNSS is on', bad['reset'], MAX_RESET_FLIGHTS)):
        p = len(v) <= lim
        ok &= p
        L.append(f"{'PASS' if p else 'FAIL'} {n}: {len(v)} (at most {lim}) {v[:12] if v else ''}")
    if d:
        rj = [r['rej'] / max(r['rej'] + r['fused'], 1) for r in d.values()]
        L.append(f'info: heading samples rejected, median {np.median(rj):.3f}, max {max(rj):.3f}')
    L.append(('GATE PASS' if ok else 'GATE FAIL') + f' ({FLYER}, {len(d)} flights)')
    return ok, L


def load(folder):
    d = {}
    for f in glob.glob(os.path.join(folder, '**', f'fc_{FLYER}_*.mat'), recursive=True):
        d[int(re.search(r'_(\d{5})\.mat$', f)[1])] = read(f)
    return d


def selftest():
    want = seeds()
    good = {s: dict(entered=True, out=False, resets=0, fused=100, rej=2, err=5.0, tilt=40.0) for s in want}
    res = [len(want) == 139, gate(good, want)[0]]
    for k, v in (('entered', False), ('err', 10.1), ('err', np.nan), ('tilt', 61.0)):
        q = {s: dict(r) for s, r in good.items()}
        q[want[3]][k] = v
        res.append(not gate(q, want)[0])
    res.append(gate({s: dict(r, out=True) for s, r in good.items()}, want)[0])      # out = the final pass ended at e_stop (1000 m), the normal end after the entry (L40)
    q = {s: dict(r) for s, r in good.items()}
    del q[want[0]]
    res.append(not gate(q, want)[0])
    for n in (MAX_RESET_FLIGHTS, MAX_RESET_FLIGHTS + 1):
        q = {s: dict(r, resets=int(i < n)) for i, (s, r) in enumerate(good.items())}
        res.append(gate(q, want)[0] == (n <= MAX_RESET_FLIGHTS))
    with tempfile.TemporaryDirectory() as td:
        t = np.arange(1.0, 101.0)
        ev = np.vstack([np.full((2, 100), np.nan), np.where(t < 25, 30.0, 3.0), np.where(t > 80, 50.0, 4.0)])      # large errors only in the outage and after the entry
        r = dict(entered=1, out=0, t_loss=200.0, hd=dict(n_reset_g=0, n_fused=9, n_rej=1), events=dict(t_regain=210.0, t_entry=275.0), env=dict(t=t, ev=ev, tilt=np.radians(np.where(t > 80, 90.0, 30.0))))
        sio.savemat(os.path.join(td, f'fc_{FLYER}_92651.mat'), dict(r=r))
        x = load(td)[92651]
        res += [abs(x['err'] - 5) < 1e-9, abs(x['tilt'] - 30) < 1e-9, x['entered']]
    print('hd_gate selftest: ' + ('ALL PASS' if all(res) else f'FAIL {res}'))
    return 0 if all(res) else 1


if __name__ == '__main__':
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('--mats')
    ap.add_argument('--selftest', action='store_true')
    a = ap.parse_args()
    if a.selftest:
        sys.exit(selftest())
    ok, L = gate(load(a.mats), seeds())
    print('\n'.join(L))
    sys.exit(0 if ok else 1)
