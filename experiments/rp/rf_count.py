"""RF stage 0 (analysis/staged/env/RF_criteria.md Sections 3 and 5): count the valid outages in public PX4 logs. Runs no filter.
  python3 -I rf_count.py --db dbinfo.json --old DIR_V5 DIR_V6 --out DIR [--workers 4]      download, assess, delete; a second run skips finished logs and tries the failed downloads again
  python3 -I rf_count.py --db dbinfo.json --old DIR_V5 DIR_V6 --out DIR --report CSV       the verdict and the table per log
  ... --ext                                                                               the larger pool of RF_criteria.md Section 9 as well: other autopilot boards, and vehicles with one log
  python3 -I rf_count.py --selftest
Vehicles opened by the surveys RP / RP2 keep their logs (only those that were usable, or lacked a topic other than GNSS, are opened again, to read the velocity). All other vehicles with at least two logs: two different logs, random.Random(92104)."""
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
import rp_survey as RP  # noqa: E402

T_PRE, T_MOVE, V_STD, T_OUT, SEP, SEED, SEED_EXT = 300.0, 60.0, 1.5, 60.0, 60.0, 92104, 92105      # CHECK: RF_criteria.md Section 3 (R7, cuts)
NEED = dict(test=30, dev=20)                                                      # CHECK: Section 5, stage 0


def read(path):
    """As RP.read, but every instance of a topic counts (bug L41)."""
    from pyulog import ULog
    want = ['sensor_combined', 'vehicle_gps_position', 'sensor_gps', 'vehicle_attitude', 'vehicle_local_position', 'vehicle_land_detected', 'vehicle_air_data', 'vehicle_magnetometer', 'vehicle_imu_status', 'sensor_mag', 'sensor_baro', 'sensor_accel']
    d = {}
    for x in ULog(path, want).data_list:
        d.setdefault((x.name, x.multi_id), x.data)
    get = lambda *n: next((d[(k, i)] for k in n for i in range(8) if (k, i) in d), None)
    s, g, q, lp, ld = get('sensor_combined'), get('vehicle_gps_position', 'sensor_gps'), get('vehicle_attitude'), get('vehicle_local_position'), get('vehicle_land_detected')
    miss = [n for n, x in (('imu', s), ('gnss', g), ('att', q), ('lpos', lp), ('land', ld), ('baro', get('vehicle_air_data', 'sensor_baro')), ('mag', get('vehicle_magnetometer', 'sensor_mag'))) if x is None]
    if miss:
        return dict(missing=miss)
    lat, lon = (np.asarray(g['latitude_deg'], float), np.asarray(g['longitude_deg'], float)) if 'latitude_deg' in g else (g['lat']*1e-7, g['lon']*1e-7)
    t0 = float(s['timestamp'][0]); fix = np.asarray(g['fix_type'])
    sec = lambda x: (np.asarray(x, float) - t0)*1e-6
    clip = [np.asarray(st[k], float) for (n, _), st in d.items() if n == 'vehicle_imu_status' for k in st if k.startswith('accel_clipping')]
    dev = sorted({int(st[k][0]) for (n, _), st in d.items() if n in ('vehicle_imu_status', 'sensor_accel') for k in st if k in ('accel_device_id', 'device_id') and len(st[k])})
    lat0 = np.median(lat[fix >= 3]) if (fix >= 3).any() else 0.0
    return dict(ti=sec(s['timestamp']), tg=sec(g['timestamp']), fix=fix, eph=np.asarray(g['eph'], float), pn=np.radians(lat - lat0)*6378137.0, pe=np.radians(lon - np.median(lon))*6378137.0*math.cos(math.radians(lat0)),
                vn=np.asarray(g['vel_n_m_s'], float), ve=np.asarray(g['vel_e_m_s'], float), tl=sec(ld['timestamp']), landed=np.asarray(ld['landed']), clip=(float(sum(c.max() - c.min() for c in clip)) if clip else None), dev=dev)


def r7(t, vn, ve, c):
    """Rule R7 for a cut at time c in a window that starts at t[0]: (ok, t_pre, t_move, v_std)."""
    k = int(np.searchsorted(t, c + 1e-9, side='right'))
    if k < 3:
        return False, 0.0, 0.0, 0.0
    sp = np.hypot(vn[:k], ve[:k]); pre, mv = float(c - t[0]), float(np.diff(t[:k])[sp[1:] >= RP.V_MOVE].sum())
    s = float(math.sqrt(max(np.linalg.eigvalsh(np.cov(vn[:k], ve[:k]))[0], 0.0)))
    return pre >= T_PRE and mv >= T_MOVE and s >= V_STD and t[-1] - c >= T_OUT, pre, mv, s


def cuts(t, vn, ve):
    """The cuts of one usable window: earliest valid, halfway, last (Section 3). -> list of (cut, t_pre, t_move, v_std)."""
    end = t[-1] - T_OUT
    first = next((c for c in np.arange(t[0] + T_PRE, end + 1e-9, 1.0) if r7(t, vn, ve, c)[0]), None)
    if first is None:
        return []
    C = [first] + ([(first + end)/2] if end - first >= 2*SEP else []) + ([end] if end - first >= SEP else [])
    return [(float(c), *r7(t, vn, ve, c)[1:]) for c in C if r7(t, vn, ve, c)[0]]


def assess(d):
    r, box = {}, {}
    if 'missing' in d:
        return dict(fail=['U0'], missing=d['missing'], cuts=[])
    W = RP.windows
    r = RP.assess(d)
    r['cuts'], r['dev'] = [], d.get('dev')
    if r['fail']:
        return r
    air = d['landed'][np.clip(np.searchsorted(d['tl'], d['tg'], side='right') - 1, 0, None)] == 0
    for a, b in W(air & (d['fix'] >= 3) & (d['eph'] <= RP.EPH), d['tg']):      # the window RP.assess chose is the usable one of this length
        if abs(d['tg'][b] - d['tg'][a] - r['t']) < 1e-9 and not box:
            box = dict(a=a, b=b + 1)
    s = slice(box['a'], box['b'])
    r['cuts'] = cuts(d['tg'][s], d['vn'][s], d['ve'][s])
    if not r['cuts']:
        r['fail'] = ['R7']
    return r


def jobs(db, old):
    out = []
    for b, dr in zip(('v5', 'v6'), old):
        B = RP.BOARDS[b]; v, _ = RP.candidates(db, B); seen = set()
        for h, u, e in RP.sample(v, B):
            seen.add(u); r = json.load(open(os.path.join(dr, e['log_id'] + '.json')))
            out.append((h, u, e, b, not r['fail'] or ('missing' in r and 'gnss' not in r['missing'])))
        rng = random.Random(SEED)
        for u in sorted(u for u in v if len(v[u]) >= 2 and u not in seen):
            L = {}
            for e in sorted(v[u], key=lambda e: e['log_id']):
                L.setdefault(e['duration_s'], e)
            L = sorted(L.values(), key=lambda e: e['log_id'])
            out += [(RP.half(u), u, e, b, True) for e in rng.sample(L, min(2, len(L)))]
    return out


def jobs_ext(db, old):
    """The larger pool (Section 9), fixed before any of its logs is opened: every vehicle not drawn above that has a log of at least 360 s (300 s before the cut and 60 s after it), on
    any board that is not a simulator; two different logs, one if there is no second."""
    used = RP.BOARDS['v5']['hw'] + RP.BOARDS['v6']['hw']; seen = {j[1] for j in old}
    sim = lambda h: not h or any(w in h.upper() for w in ('SIM', 'SITL', 'HIL', 'X86'))
    hw = tuple(sorted({h for e in db if not sim(h := str(e.get('sys_hw') or ''))})); rng = random.Random(SEED_EXT); out = []
    v, _ = RP.candidates(db, dict(hw=hw, dedupe=True))
    for u in sorted(v):
        L = sorted((e for e in v[u] if e['duration_s'] >= T_PRE + T_OUT), key=lambda e: e['log_id'])
        if u not in seen and L and set(u) - set('0-'):
            out += [(RP.half(u), u, e, 'same' if e['sys_hw'] in used else 'other', True) for e in rng.sample(L, min(2, len(L)))]
    return out


def one(job, out):
    h, u, e, b, _ = job; dst = os.path.join(out, e['log_id'] + '.json'); tmp = dst[:-5] + '.tmp'
    if os.path.exists(dst) and 'note' not in json.load(open(dst)):
        return
    r = dict(fail=['U0'], cuts=[])
    try:
        with urllib.request.urlopen(e['download_url'], timeout=120) as q:
            size = float(q.headers.get('Content-Length') or 0)
            if size > RP.MAX_B:
                r['skipped'] = 'size'
            else:
                with open(tmp, 'wb') as f:
                    while (x := q.read(1 << 20)):
                        f.write(x)
        if 'skipped' not in r:
            r = assess(read(tmp))
    except Exception as x:
        r = dict(fail=['U0'], cuts=[], note=f'error: {type(x).__name__}')
    if os.path.exists(tmp):
        os.remove(tmp)
    r.update(log_id=e['log_id'], half=h, vehicle=hashlib.sha256(u.encode()).hexdigest()[:10], boards=b, hw=e['sys_hw'], dur=e.get('duration_s'))
    json.dump(r, open(dst, 'w')); time.sleep(1.0)


def real(r):
    """U7 (Section 9): a log whose accelerometer is PX4's simulated one (device type 0x14, drv_sensor.h) is not a real flight."""
    return dict(r, fail=r['fail'] + ['U7'], cuts=[]) if any((int(i) >> 16) & 255 == 0x14 for i in (r.get('dev') or [])) else r


def verdict(R):
    """R: rows of all jobs. -> (go, lines). Two logs of a vehicle with the same duration count once (double upload)."""
    ok, seen = [], set()
    for r in sorted(R, key=lambda r: r['log_id']):
        if r['cuts'] and (r['vehicle'], r['dur']) not in seen:
            seen.add((r['vehicle'], r['dur'])); ok.append(r)
    n = {h: len({r['vehicle'] for r in ok if r['half'] == h}) for h in NEED}
    L = [f'{h}: {n[h]} vehicles (needed {NEED[h]}), {sum(r["half"] == h for r in ok)} flights, {sum(len(r["cuts"]) for r in ok if r["half"] == h)} outages; by board ' + str(dict(collections.Counter(r['hw'] for r in ok if r['half'] == h))) for h in NEED]
    go = all(n[h] >= NEED[h] for h in NEED)
    return go, L + ['STAGE 0: ' + ('GO ON' if go else 'STOP, too few vehicles')]


def selftest():
    def mk(T=700.0, v=5.0, still=0.0, line=False, fg=5.0):
        t = np.arange(0, T, 1/fg); a = 2*np.pi*t/60; m = t >= still
        return t, np.where(m, v*np.cos(a), 0.), np.where(m, 0. if line else v*np.sin(a), 0.)
    c = cuts(*mk()); res = [[round(x[0]) for x in c] == [300, 470, 640], abs(c[0][3] - 5/math.sqrt(2)) < .05, abs(c[0][1] - 300) < 1e-6]
    res += [[round(x[0]) for x in cuts(*mk(T=400.0))] == [300], [round(x[0]) for x in cuts(*mk(T=425.0))] == [300, 365], cuts(*mk(T=355.0)) == [], cuts(*mk(line=True)) == [], cuts(*mk(v=2.9)) == [], cuts(*mk(v=0.1)) == []]
    q = mk(still=290.0); late = cuts(*q); c0 = late[0][0]; res += [350 < c0 < 380 and r7(*q, c0)[0] and not r7(*q, c0 - 1)[0], late[0][2] >= 60, late[0][3] >= 1.5]      # 60 s of motion at 350 s, but the speed varies enough only later
    t, vn, ve = mk(); ti = np.arange(0, 700, .005)
    d = dict(ti=ti, tg=t, fix=np.full(t.size, 3), eph=np.full(t.size, .9), pn=np.cumsum(vn)/5, pe=np.cumsum(ve)/5, vn=vn, ve=ve, tl=np.array([0.]), landed=np.array([0]), clip=0., dev=[1])
    res += [len(assess(d)['cuts']) == 3, assess(dict(d, eph=np.where((t > 350) & (t < 352), 3., .9)))['fail'] in (['R7'], []), assess(dict(d, clip=2.))['cuts'] == [], assess(dict(missing=['mag']))['fail'] == ['U0']]
    x = assess(dict(d, eph=np.where((t > 200) & (t < 202), 3., .9))); res += [len(x['cuts']) >= 1 and abs(x['cuts'][0][0] - 502) < 1.5]      # the window starts again after a gap: 300 s count from there
    row = lambda i, h, c=1, dur=400: dict(log_id=f'{h}{i}{dur}{c}', half=h, vehicle=f'{h}{i}', dur=dur, cuts=[0]*c, hw='x')
    A = [row(i, 'test') for i in range(30)] + [row(i, 'dev') for i in range(20)]
    res += [verdict(A)[0], not verdict(A[1:])[0], not verdict(A[:-1])[0], '30 flights' in verdict(A + [dict(row(0, 'test'), log_id='zz')])[1][0], '31 flights' in verdict(A + [row(0, 'test', dur=500)])[1][0], not verdict(A[1:] + [row(99, 'test', c=0)])[0]]
    e0 = dict(mav_type='Quadrotor', flight_modes=[2], estimator='EKF2', airframe_name='S500', sys_autostart_id=4014, log_date='2026-12-01')
    db = [dict(e0, log_id=f'{i:03d}', duration_s=400, log_date='2026-01-01', sys_hw='PX4_FMU_V5', vehicle_uuid=f'p{i}') for i in range(160)]
    db += [dict(e0, log_id=f'{u}{i}', duration_s=d, sys_hw=h, vehicle_uuid=u) for u, h, D in (('a', 'CUAV_NORA', (400, 500, 600)), ('b', 'PX4_FMU_V6C', (400,)), ('c', 'CUAV_NORA', (359, 300)), ('d', 'PX4_SITL', (400,)), ('0-0', 'CUAV_NORA', (400,)), ('f', 'CUAV_NORA', (400, 350)), ('g', 'CUAV_NORA', (400,)))
           for i, d in enumerate(D)]
    x = jobs_ext(db, [(None, 'g')] + [(None, f'p{i}') for i in range(160)]); y = collections.Counter(j[1] for j in x)
    res += [dict(y) == {'a': 2, 'b': 1, 'f': 1}, {j[1]: j[3] for j in x} == {'a': 'other', 'b': 'same', 'f': 'other'}, all(j[2]['duration_s'] >= 360 for j in x), x == jobs_ext(db, [(None, 'g')] + [(None, f'p{i}') for i in range(160)])]
    y = [real(dict(fail=[], cuts=[0], dev=[v])) for v in (0x14 << 16 | 8, 0x38 << 16 | 0x14, 1310988)]; res += [y[0]['cuts'] == [] and y[0]['fail'] == ['U7'], y[1]['cuts'] == [0], y[2]['fail'] == ['U7'], real(dict(fail=['U0'], cuts=[]))['fail'] == ['U0']]
    print('rf_count selftest: ' + (f'ALL PASS ({len(res)})' if all(res) else f'FAIL {[i for i, r in enumerate(res) if not r]}'))
    return 0 if all(res) else 1


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('--db'); ap.add_argument('--old', nargs=2); ap.add_argument('--out'); ap.add_argument('--workers', type=int, default=4); ap.add_argument('--report'); ap.add_argument('--dry', action='store_true'); ap.add_argument('--ext', action='store_true'); ap.add_argument('--selftest', action='store_true')
    a = ap.parse_args()
    if a.selftest:
        return selftest()
    db = RP.load(a.db); J = jobs(db, a.old); J += jobs_ext(db, J) if a.ext else []; todo = [j for j in J if j[4]]
    print(f'{len({j[1] for j in J})} vehicles, {len(J)} logs, {len(todo)} to open; by half {dict(collections.Counter(j[0] for j in todo))}, by pool {dict(collections.Counter(j[3] for j in todo))}', flush=True)
    if a.dry:
        return 0
    os.makedirs(a.out, exist_ok=True)
    if not a.report:
        with cf.ProcessPoolExecutor(a.workers) as ex:
            list(ex.map(one, todo, [a.out]*len(todo)))
        return 0
    R = [json.load(open(os.path.join(a.out, j[2]['log_id'] + '.json'))) for j in todo]; R = [real(r) for r in R]
    err = [r['log_id'] for r in R if 'note' in r]
    print(f'opened {len(R)}, unreadable or not downloaded {len(err)}, above 300 MB {sum("skipped" in r for r in R)}; reasons {dict(collections.Counter(k for r in R for k in r["fail"]))}')
    with open(a.report, 'w', newline='') as f:
        w = csv.writer(f); w.writerow(['log_id', 'half', 'vehicle', 'hw', 'dur', 'window', 'imu_rate', 'gnss_rate', 'v_med', 'fail', 'accel_ids', 'cut', 't_pre', 't_move', 'v_std'])
        for r in sorted(R, key=lambda r: r['log_id']):
            b = [r['log_id'], r['half'], r['vehicle'], r['hw'], r['dur']] + [round(r[k], 3) if r.get(k) is not None else '' for k in ('t', 'imu_rate', 'gnss_rate', 'v_med')] + ['+'.join(r['fail']), ' '.join(map(str, r.get('dev') or []))]
            for c in r['cuts'] or [('', '', '', '')]:
                w.writerow(b + [round(x, 2) if x != '' else '' for x in c])
    print('\n'.join(verdict(R)[1]))
    return 0


if __name__ == '__main__':
    sys.exit(main())
