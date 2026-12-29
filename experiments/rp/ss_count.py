"""SS (analysis/staged/env/SS_criteria.md): the straight and steady outages of public PX4 logs. Runs no filter.
  python3 -I ss_count.py --dev  --out DIR [--workers 4]                                            Stage D: the RF dev logs again, cuts away from the old ones
  python3 -I ss_count.py --new --db dbinfo.json --old DIR_V5 DIR_V6 --rf DIR --out DIR              Stage T: vehicles no filter has seen, and unopened logs of the RF test vehicles
  python3 -I ss_count.py (--dev | --new ...) --out DIR --report CSV                                the table and the count
  python3 -I ss_count.py --selftest
A second run skips finished logs. Logs are deleted after reading; kept per log: log_id, hashed vehicle, counts and numbers."""
import argparse
import collections
import concurrent.futures as cf
import csv
import hashlib
import json
import math
import os
import random
import sys
import time
import urllib.request

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rf_count as C  # noqa: E402
import rf_fetch as F  # noqa: E402
import rp_survey as RP  # noqa: E402

YAW, DV, T_ST, GAP, SEP, AWAY = 15.0, 1.5, 40.0, 0.5, 100.0, 60.0       # CHECK: SS_criteria.md Sections 2 and 3: [deg], [m/s], [s], [s], [s], [s]
N_CUT, N_FLIGHT, N_OPEN, SEED = 3, 2, 20, 92106                        # CHECK: Sections 2 and 4
MOVING = 1.0                                                           # CHECK: [m/s] mean speed that separates hover from moving (printed only)


def steady(t, vn, ve, yaw, old=()):
    """All steady cuts of one usable window (t, velocity and unwrapped yaw [rad] at its fixes), SEP apart -> list of dicts. old: cuts to keep AWAY from."""
    out, c = [], t[0] + C.T_PRE
    while c <= t[-1] - C.T_OUT + 1e-9:
        j, e = int(np.searchsorted(t, c + 1e-9, side='right')) - 1, int(np.searchsorted(t, c + T_ST + 1e-9, side='right'))
        s = slice(j, e); dv = float(np.hypot(vn[s] - vn[j], ve[s] - ve[j]).max()); dy = float(np.degrees(np.abs(yaw[s] - yaw[j]).max()))
        if dy <= YAW and dv <= DV and np.diff(t[j:e + 1]).max() <= GAP and all(abs(c - o) >= AWAY for o in old):
            ok, pre, mv, sd = C.r7(t, vn, ve, c)
            if ok:
                out.append(dict(cut=float(c), t_pre=pre, t_move=mv, v_std=sd, vm=float(np.hypot(vn[s], ve[s]).mean()), yaw_dev=dy, dv=dv)); c += SEP
                continue
        c += 1.0
    return out


def pick(c):
    """At most N_CUT: the first, the middle one, the last."""
    return c if len(c) <= N_CUT else [c[0], c[(len(c) - 1)//2], c[-1]]


def attitude(path):
    from pyulog import ULog
    q = next(x.data for x in ULog(path, ['vehicle_attitude', 'sensor_combined']).data_list if x.name == 'vehicle_attitude')
    return np.asarray(q['timestamp'], float), np.unwrap(np.arctan2(2*(q['q[1]']*q['q[2]'] + q['q[0]']*q['q[3]']), 1 - 2*(q['q[2]']**2 + q['q[3]']**2)))


def assess(path, old=()):
    d = C.read(path); r = C.real(dict(C.assess(d), dev=d.get('dev')))
    r = dict(fail=r['fail'], t=r.get('t'), dev=r.get('dev'), n_r7=len(r['cuts']), cuts=[])
    if r['fail']:
        return r
    from pyulog import ULog
    s0 = float(next(x.data for x in ULog(path, ['sensor_combined']).data_list)['timestamp'][0]); tq, yaw = attitude(path)
    air = d['landed'][np.clip(np.searchsorted(d['tl'], d['tg'], side='right') - 1, 0, None)] == 0
    a, b = next((a, b) for a, b in RP.windows(air & (d['fix'] >= 3) & (d['eph'] <= RP.EPH), d['tg']) if abs(d['tg'][b] - d['tg'][a] - r['t']) < 1e-9)
    s = slice(a, b + 1); t = d['tg'][s]; m = np.concatenate([[True], np.diff(t) > 1e-3])
    r['cuts'] = pick(steady(t[m], d['vn'][s][m], d['ve'][s][m], np.interp(t[m], (tq - s0)*1e-6, yaw), old))
    if not r['cuts']:
        r['fail'] = ['S']
    return r


def one(meta, out, old=()):
    dst = os.path.join(out, meta['log_id'] + '.json'); tmp = dst[:-5] + '.tmp'
    if os.path.exists(dst):
        r = json.load(open(dst))
        if 'note' not in r:
            return r
    r = dict(fail=['U0'], cuts=[])
    try:
        with urllib.request.urlopen(f'https://cdn.logs.px4.io/{meta["log_id"]}.ulg', timeout=120) as q:
            if float(q.headers.get('Content-Length') or 0) > RP.MAX_B:
                r['skipped'] = 'size'
            else:
                with open(tmp, 'wb') as f:
                    while (x := q.read(1 << 20)):
                        f.write(x)
        if 'skipped' not in r:
            r = assess(tmp, old)
    except Exception as x:
        r = dict(fail=['U0'], cuts=[], note=f'error: {type(x).__name__}')
    if os.path.exists(tmp):
        os.remove(tmp)
    r.update(meta); json.dump(r, open(dst, 'w')); time.sleep(1.0)
    return r


def vehicle(job):
    """One vehicle: its logs in the drawn order until N_FLIGHT have a steady cut."""
    metas, out, old = job; n = 0
    for m in metas:
        if n == N_FLIGHT:
            break
        n += bool(one(m, out, old.get(m['log_id'], ()))['cuts'])
    return n


def meta(log_id, veh, hw, dur, half, group):
    return dict(log_id=log_id, vehicle=veh, hw=hw, dur=dur, half=half, group=group)


def jobs_dev():
    t = F.table('dev')
    old = {k: tuple(g.cut) for k, g in t.groupby('log_id')}; e = t.drop_duplicates('log_id')
    return [([meta(r.log_id, r.vehicle, r.hw, int(r.dur), 'dev', 'dev') for r in g.itertuples()], old) for _, g in e.groupby('vehicle')]


def draw(v, seen_ok, test_ok, opened):
    """v: {uuid: entries} (rf_count's filter of the index). seen_ok: vehicles with an outage in RF, test_ok: those of its test half, opened: log ids already opened. -> {uuid: (group, entries in the drawn order)}."""
    rng, out = random.Random(SEED), {}
    for u in sorted(v):
        L = sorted((e for e in v[u] if e['duration_s'] >= C.T_PRE + C.T_OUT and e['log_id'] not in opened), key=lambda e: e['log_id'])
        g = 'B' if u in test_ok else 'A' if u not in seen_ok else None
        if g and L and set(u) - set('0-'):
            out[u] = (g, rng.sample(L, min(N_OPEN, len(L))))
    return out


def jobs_new(db, old, rf):
    J = C.jobs(db, old); J += C.jobs_ext(db, J); opened, ok = {j[2]['log_id'] for j in J}, set()
    for j in J:
        p = os.path.join(rf, j[2]['log_id'] + '.json')
        if os.path.exists(p) and C.real(json.load(open(p)))['cuts']:
            ok.add(j[1])
    sim = lambda h: not h or any(w in h.upper() for w in ('SIM', 'SITL', 'HIL', 'X86'))
    v, _ = RP.candidates(db, dict(hw=tuple(sorted({h for e in db if not sim(h := str(e.get('sys_hw') or ''))})), dedupe=True))
    D = draw(v, ok, {u for u in ok if RP.half(u) == 'test'}, opened)
    return [([meta(e['log_id'], hashlib.sha256(u.encode()).hexdigest()[:10], e['sys_hw'], e['duration_s'], 'test', g) for e in L], {}) for u, (g, L) in D.items()]


def report(J, out, path):
    R = [json.load(open(p)) for ms, _ in J for m in ms if os.path.exists(p := os.path.join(out, m['log_id'] + '.json'))]
    ok = [r for r in R if r['cuts']]
    print(f'vehicles {len(J)}, logs opened {len(R)}, not downloaded or unreadable {sum("note" in r for r in R)}; reasons {dict(collections.Counter(k for r in R for k in r["fail"]))}')
    for g in sorted({r['group'] for r in ok}):
        x = [r for r in ok if r['group'] == g]
        print(f'group {g}: {len({r["vehicle"] for r in x})} vehicles, {len(x)} flights, {sum(len(r["cuts"]) for r in x)} steady outages, moving {sum(c["vm"] >= MOVING for r in x for c in r["cuts"])}')
    print('all vehicles with a steady outage:', len({r['vehicle'] for r in ok}))
    K = ['cut', 't_pre', 't_move', 'v_std', 'vm', 'yaw_dev', 'dv']
    with open(path, 'w', newline='') as f:
        w = csv.writer(f); w.writerow(['log_id', 'half', 'group', 'vehicle', 'hw', 'dur'] + K)
        for r in sorted(ok, key=lambda r: r['log_id']):
            for c in r['cuts']:
                w.writerow([r[k] for k in ('log_id', 'half', 'group', 'vehicle', 'hw', 'dur')] + [round(c[k], 3) for k in K])


def selftest():
    t = np.arange(0, 1000, .2); a = 2*np.pi*t/60; z = 0*t; fly = t < 280; vn, ve = np.where(fly, 5*np.cos(a), 4.), np.where(fly, 5*np.sin(a), z)     # circles, then straight at 4 m/s
    cu = lambda *x, **k: [round(c['cut']) for c in steady(*x, **k)]; res = [cu(t, vn, ve, z) == [300, 400, 500, 600, 700, 800, 900]]
    res += [abs(steady(t, vn, ve, z)[0]['vm'] - 4) < 1e-9, cu(t, 5*np.cos(a), 5*np.sin(a), z) == []]                                        # always turning: never
    y = np.where(t > 350, np.radians(16), 0.); res += [cu(t, vn, ve, y)[0] == 300 and cu(t, vn, ve, y)[1] == 400, cu(t, vn, ve, np.where(t > 330, np.radians(16), 0.))[0] == 331]
    res += [cu(t, vn, ve, np.where(t > 330, np.radians(14), 0.))[0] == 300, cu(t, np.where(t > 339, vn + 1.6, vn), ve, z)[0] == 340, cu(t, np.where(t > 341, vn + 1.6, vn), ve, z)[0] == 300]
    m = (t < 320) | (t > 321); res += [cu(t[m], vn[m], ve[m], z[m])[0] == 322, cu(t, vn, ve, z, old=(300., 470.)) == [360, 530, 630, 730, 830, 930]]      # a cut never spans the gap; away from old cuts
    o = cu(t, vn, ve, z, old=(300., 470.)); res += [all(abs(c - q) >= 60 for c in o for q in (300, 470)) and o[0] == 360, cu(t[:1750], vn[:1750], ve[:1750], z[:1750]) == [], cu(t, np.where(fly, 5*np.cos(a), 0.), z, z) == []]
    res += [pick([1, 2, 3]) == [1, 2, 3], pick(list(range(7))) == [0, 3, 6], pick([0, 1, 2, 3]) == [0, 1, 3]]
    e = lambda i, d=400: dict(log_id=i, duration_s=d); v = {'a': [e(f'a{i}') for i in range(30)], 'b': [e('b1'), e('b2'), e('b3', 300)], 'c': [e('c1')], 'd': [e('d1')], '0-0': [e('z')]}
    D = draw(v, {'b', 'c'}, {'b'}, {'b1'}); res += [set(D) == {'a', 'b', 'd'}, D['a'][0] == 'A' and len(D['a'][1]) == 20 and len({x['log_id'] for x in D['a'][1]}) == 20, D['b'] == ('B', [e('b2')]), D == draw(v, {'b', 'c'}, {'b'}, {'b1'})]
    print('ss_count selftest: ' + (f'ALL PASS ({len(res)})' if all(res) else f'FAIL {[i for i, r in enumerate(res) if not r]}'))
    return 0 if all(res) else 1


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('--dev', action='store_true'); ap.add_argument('--new', action='store_true'); ap.add_argument('--db'); ap.add_argument('--old', nargs=2); ap.add_argument('--rf'); ap.add_argument('--out'); ap.add_argument('--workers', type=int, default=4)
    ap.add_argument('--report'); ap.add_argument('--dry', action='store_true'); ap.add_argument('--selftest', action='store_true')
    a = ap.parse_args()
    if a.selftest:
        return selftest()
    J = jobs_dev() if a.dev else jobs_new(RP.load(a.db), a.old, a.rf)
    print(f'{len(J)} vehicles, at most {sum(len(m) for m, _ in J)} logs; groups {dict(collections.Counter(m[0]["group"] for m, _ in J))}', flush=True)
    if a.report:
        report(J, a.out, a.report)
    elif not a.dry:
        os.makedirs(a.out, exist_ok=True)
        with cf.ProcessPoolExecutor(a.workers) as ex:
            print('vehicles with a steady flight', sum(n > 0 for n in ex.map(vehicle, [(m, a.out, o) for m, o in J], chunksize=4)))
    return 0


if __name__ == '__main__':
    sys.exit(main())
