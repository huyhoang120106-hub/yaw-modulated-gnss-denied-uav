"""RP survey of public Pixhawk 4 logs (analysis/staged/env/RP_survey_criteria.md). Counts and filters logs; runs no estimator.
  python3 -I rp_survey.py --db dbinfo.json --out DIR [--workers 4] [--limit n]     download, assess, delete; re-running skips finished logs
  python3 -I rp_survey.py --db dbinfo.json --out DIR --report                      the verdict
  python3 -I rp_survey.py --selftest
--boards v6: Pixhawk 6C and 6X (RP2_survey_criteria.md); default v5: Pixhawk 4 (RP_survey_criteria.md)"""
import argparse
import collections
import concurrent.futures as cf
import gzip
import hashlib
import json
import math
import os
import random
import sys
import time
import urllib.request

import numpy as np

MODES = {2, 3, 4, 5}
WIN, EPH, GAP_G, RATE_G, RATE_I, GAP_I, MISS_I, V_MOVE, T_MOVE, JUMP = 240.0, 2.0, 1.0, 4.0, 190.0, 0.1, 0.01, 3.0, 60.0, 3.0     # CHECK: criteria Section 2
N_LOG, MAX_B, NEED = 2, 300e6, 80                                                                                      # CHECK: Sections 1 and 3
BOARDS = dict(v5=dict(hw=('PX4_FMU_V5',), seed=92102, n=60, dedupe=False), v6=dict(hw=('PX4_FMU_V6C', 'PX4_FMU_V6X'), seed=92103, n=120, dedupe=True))
RULES = ('U0', 'U1', 'U2', 'U3', 'U4', 'U5', 'U6')


def load(p):
    b = open(p, 'rb').read()
    return json.loads(gzip.decompress(b) if b[:2] == b'\x1f\x8b' else b)


def gnss_quad(e):
    return e.get('mav_type') == 'Quadrotor' and 'SITL' not in str(e.get('sys_hw')) and bool(MODES & set(e.get('flight_modes') or []))


def p1_ids(db):
    v5 = sorted(e['log_id'] for e in db if e['log_date'] <= '2026-10-31' and gnss_quad(e) and (e.get('duration_s') or 0) >= 180 and e['sys_hw'] == 'PX4_FMU_V5')
    return set(random.Random(92101).sample(v5, 150)), len(v5)


def half(uuid):
    return 'dev' if hashlib.sha256(('rp1:' + uuid).encode()).digest()[0] % 2 == 0 else 'test'


def candidates(db, b):
    old, n_old = p1_ids(db)
    v, seen = collections.defaultdict(list), set()
    for e in sorted(db, key=lambda e: e['log_id']) if b['dedupe'] else db:
        if (gnss_quad(e) and e['sys_hw'] in b['hw'] and e.get('estimator') == 'EKF2' and (e.get('duration_s') or 0) >= 300 and e.get('vehicle_uuid') and e['log_id'] not in old
                and not any(w in str(e.get('airframe_name')).upper() for w in ('HIL', 'SIH', 'SIMUL')) and e.get('sys_autostart_id') not in (1001, 1100, 1101, 1102)):
            k = (e['vehicle_uuid'], e['duration_s'])
            if not (b['dedupe'] and k in seen):
                v[e['vehicle_uuid']].append(e)
            seen.add(k)
    return v, n_old


def sample(v, b):
    rng, out = random.Random(b['seed']), []
    for h in ('dev', 'test'):
        for u in rng.sample(sorted(u for u in v if len(v[u]) >= 2 and half(u) == h), b['n']):
            out += [(h, u, e) for e in rng.sample(sorted(v[u], key=lambda e: e['log_id']), N_LOG)]
    return out


def read(path):
    from pyulog import ULog
    want = ['sensor_combined', 'vehicle_gps_position', 'sensor_gps', 'vehicle_attitude', 'vehicle_local_position', 'vehicle_land_detected', 'vehicle_air_data', 'vehicle_magnetometer', 'vehicle_imu_status', 'estimator_status']
    u, d = ULog(path, want), {}
    for x in u.data_list:
        d.setdefault((x.name, x.multi_id), x.data)
    get = lambda *n: next((d[(k, 0)] for k in n if (k, 0) in d), None)
    s, g, q, lp, ld = get('sensor_combined'), get('vehicle_gps_position', 'sensor_gps'), get('vehicle_attitude'), get('vehicle_local_position'), get('vehicle_land_detected')
    miss = [n for n, x in (('imu', s), ('gnss', g), ('att', q), ('lpos', lp), ('land', ld), ('baro', get('vehicle_air_data')), ('mag', get('vehicle_magnetometer'))) if x is None]
    if miss:
        return dict(missing=miss)
    if 'latitude_deg' in g:
        lat, lon = np.asarray(g['latitude_deg'], float), np.asarray(g['longitude_deg'], float)
    else:
        lat, lon = g['lat']*1e-7, g['lon']*1e-7
    t0 = float(s['timestamp'][0])
    sec = lambda x: (np.asarray(x, float) - t0)*1e-6
    clip = [np.asarray(st[k], float) for (n, _), st in d.items() if n == 'vehicle_imu_status' for k in st if k.startswith('accel_clipping')]
    lat0 = np.median(lat[np.asarray(g['fix_type']) >= 3]) if (np.asarray(g['fix_type']) >= 3).any() else 0.0
    return dict(ti=sec(s['timestamp']), acc=np.column_stack([s[f'accelerometer_m_s2[{i}]'] for i in range(3)]), tg=sec(g['timestamp']), fix=np.asarray(g['fix_type']), eph=np.asarray(g['eph'], float),
                pn=np.radians(lat - lat0)*6378137.0, pe=np.radians(lon - np.median(lon))*6378137.0*math.cos(math.radians(lat0)), vn=np.asarray(g['vel_n_m_s'], float), ve=np.asarray(g['vel_e_m_s'], float),
                tq=sec(q['timestamp']), q=np.column_stack([q[f'q[{i}]'] for i in range(4)]), tl=sec(ld['timestamp']), landed=np.asarray(ld['landed']), clip=(float(sum(c.max() - c.min() for c in clip)) if clip else None))


def windows(ok, t):
    out, a = [], None
    for i in range(t.size):
        if ok[i] and a is not None and t[i] - t[i - 1] > GAP_G:
            out.append((a, i - 1))
            a = i
        elif ok[i] and a is None:
            a = i
        elif not ok[i] and a is not None:
            out.append((a, i - 1))
            a = None
    return out + ([(a, t.size - 1)] if a is not None else [])


def drag_fit(d, a, b):
    """Constant wind, linear drag, body x/y offset: f_xy = -k (R' v)_xy + (R' k w)_xy + b, on 1 s means. Returns k [1/s], |w| [m/s], share of variance explained."""
    tt = np.arange(a, b - 1, 1.0)
    i = np.searchsorted(d['ti'], np.append(tt, tt[-1] + 1))
    if (np.diff(i) < 50).any():
        return None
    f = np.add.reduceat(d['acc'], i[:-1])[:, :2]/np.diff(i)[:, None]
    if i[-1] < d['ti'].size:
        f[-1] = d['acc'][i[-2]:i[-1], :2].mean(0)
    w, x, y, z = d['q'][np.clip(np.searchsorted(d['tq'], tt + 0.5), 0, d['tq'].size - 1)].T
    bx = np.column_stack([1 - 2*(y*y + z*z), 2*(x*y + w*z)])
    by = np.column_stack([2*(x*y - w*z), 1 - 2*(x*x + z*z)])
    v = np.column_stack([np.interp(tt + 0.5, d['tg'], d['vn']), np.interp(tt + 0.5, d['tg'], d['ve'])])
    o, e = np.zeros(tt.size), np.ones(tt.size)
    A = np.vstack([np.column_stack([-(bx*v).sum(1), bx, e, o]), np.column_stack([-(by*v).sum(1), by, o, e])])
    yv = np.concatenate([f[:, 0], f[:, 1]])
    c = np.linalg.lstsq(A, yv, rcond=None)[0]
    r = yv - A @ c
    y0 = np.concatenate([f[:, 0] - f[:, 0].mean(), f[:, 1] - f[:, 1].mean()])
    return dict(cond=float(np.linalg.cond(A)), k=float(c[0]), wind=float(np.hypot(c[1], c[2])/abs(c[0])) if abs(c[0]) > 1e-6 else None, r2=float(1 - (r @ r)/(y0 @ y0)))


def assess(d, fit=False):
    r = dict(fail=[], n_win=0)
    if 'missing' in d:
        return dict(r, fail=['U0'], missing=d['missing'])
    air = d['landed'][np.clip(np.searchsorted(d['tl'], d['tg'], side='right') - 1, 0, None)] == 0
    W = windows(air & (d['fix'] >= 3) & (d['eph'] <= EPH), d['tg'])
    r['longest'] = float(max([d['tg'][b] - d['tg'][a] for a, b in W], default=0.0))
    W = [(a, b) for a, b in W if d['tg'][b] - d['tg'][a] >= WIN]
    r['n_win'], r['clip'] = len(W), d['clip']
    best = None
    for a, b in W:
        s, tg = slice(a, b + 1), d['tg'][a:b + 1]
        ti = d['ti'][(d['ti'] >= tg[0]) & (d['ti'] <= tg[-1])]
        di, dg = np.diff(ti), np.diff(tg)
        sp = np.hypot(d['vn'][s], d['ve'][s])
        jn = np.diff(d['pn'][s]) - 0.5*(d['vn'][s][1:] + d['vn'][s][:-1])*dg
        je = np.diff(d['pe'][s]) - 0.5*(d['ve'][s][1:] + d['ve'][s][:-1])*dg
        x = dict(t=float(tg[-1] - tg[0]), gnss_rate=float(1/np.median(dg)), imu_rate=float(1/np.median(di)) if di.size else 0.0, imu_gap=float(di.max()) if di.size else 9e9,
                 imu_miss=float(max(0, 1 - ti.size*np.median(di)/(tg[-1] - tg[0]))) if di.size else 1.0, t_move=float(dg[sp[1:] >= V_MOVE].sum()), v_med=float(np.median(sp)), jump=float(np.hypot(jn, je).max()))
        x['fail'] = [k for k, bad in (('U2', x['gnss_rate'] < RATE_G), ('U3', x['imu_rate'] < RATE_I or x['imu_gap'] > GAP_I or x['imu_miss'] > MISS_I), ('U4', x['t_move'] < T_MOVE),
                                      ('U5', d['clip'] is not None and d['clip'] > 0), ('U6', not x['jump'] <= JUMP)) if bad]
        x['ab'] = (float(tg[0]), float(tg[-1]))
        if best is None or (len(x['fail']), -x['t']) < (len(best['fail']), -best['t']):
            best = x
    if best is None:
        return dict(r, fail=['U1'])
    ab = best.pop('ab')
    r.update(best)
    if fit and not r['fail']:
        r['fit'] = drag_fit(d, *ab)
    return r


def one(job, out):
    h, u, e = job
    dst = os.path.join(out, e['log_id'] + '.json')
    if os.path.exists(dst):
        return
    r, tmp = dict(fail=['U0']), os.path.join(out, e['log_id'] + '.tmp')
    try:
        with urllib.request.urlopen(e['download_url'], timeout=120) as q:
            size = float(q.headers.get('Content-Length') or 0)
            if size > MAX_B:
                r['note'] = 'skipped: size'
            else:
                with open(tmp, 'wb') as f:
                    while (b := q.read(1 << 20)):
                        f.write(b)
        if 'note' not in r:
            r = assess(read(tmp), fit=h == 'dev')
        r['mb'] = size/1e6
    except Exception as x:
        r['note'] = f'error: {type(x).__name__}: {str(x)[:120]}'
    if os.path.exists(tmp):
        os.remove(tmp)
    r.update(log_id=e['log_id'], half=h, vehicle=hashlib.sha256(u.encode()).hexdigest()[:10], ver=e.get('ver_sw_release'), dur=e.get('duration_s'))
    json.dump(r, open(dst, 'w'))
    time.sleep(1.0)


def wilson(k, n, z=1.96):
    p, c = k/n, z*z/n
    m, s = (p + c/2)/(1 + c), z*math.sqrt(p*(1 - p)/n + c/(4*n))/(1 + c)
    return m - s, m + s


def report(R, n_pool):
    L, ve = [], collections.defaultdict(list)
    for r in R:
        ve[(r['half'], r['vehicle'])].append(not r['fail'])
    ok = {k: sum(v) for k, v in ve.items()}
    n, k = len(ve), sum(v > 0 for v in ok.values())
    lo, hi = wilson(k, n)
    both = all(any(v > 0 for (h, _), v in ok.items() if h == x) for x in ('dev', 'test'))
    good = n_pool*lo >= NEED and both
    L.append(f'logs {len(R)}, vehicles {n}; usable flights {sum(not r["fail"] for r in R)}; notes {dict(collections.Counter(r["note"][:30] for r in R if "note" in r))}')
    L.append('logs failing each rule (a log can fail several; U1 hides U2-U6): ' + ', '.join(f'{u} {sum(u in r["fail"] for r in R)}' for u in RULES))
    L.append(f'clipping not evaluable: {sum(r.get("clip") is None and "longest" in r for r in R)}')
    for h in ('dev', 'test'):
        L.append(f'{h}: usable flights {sum(not r["fail"] for r in R if r["half"] == h)}, vehicles with one {sum(v > 0 for (x, _), v in ok.items() if x == h)}, with two {sum(v > 1 for (x, _), v in ok.items() if x == h)}')
    U = [r for r in R if not r['fail']]
    if U:
        L.append('usable windows: ' + ', '.join(f'>= {t} s: {sum(r["t"] >= t for r in U)}' for t in (240, 300, 420, 600)) + f'; median speed {np.median([r["v_med"] for r in U]):.1f} m/s')
    A = [r['fit'] for r in U if r.get('fit') and r['fit']['wind'] is not None]
    F = [f for f in A if f['cond'] < 100]                    # CHECK: above, the wind and the accelerometer offset cannot be told apart (constant heading)
    if F:
        q = lambda x: ' / '.join(f'{v:.2f}' for v in np.percentile(x, [10, 50, 90]))
        L.append(f'dev fit (p10 / median / p90, n = {len(F)} of {len(A)}, the rest has too little heading change): drag {q([f["k"] for f in F])} 1/s, wind {q([f["wind"] for f in F])} m/s, variance explained {q([f["r2"] for f in F])}')
    L.append(f'vehicles with a usable flight: {k} of {n} = {k/n:.3f} [{lo:.3f}, {hi:.3f}]; pool {n_pool} vehicles -> at least {n_pool*lo:.0f} (need {NEED})')
    L.append('VERDICT: ' + ('ENOUGH' if good else 'NOT ENOUGH'))
    return good, L


def selftest():
    rng, res = np.random.default_rng(1), []

    def mk(T=300.0, v=5.0, eph=0.9, fi=200.0, fg=5.0, clip=0.0, wind=(3.0, -4.0), k=0.3):
        ti, tg = np.arange(0, T, 1/fi), np.arange(0, T, 1/fg)
        psi = lambda t: 2*np.pi*t/60
        vn, ve = v*np.cos(psi(tg)), v*np.sin(psi(tg))
        w = 2*np.pi/60
        rn, re = v*np.cos(psi(ti)) - wind[0], v*np.sin(psi(ti)) - wind[1]
        yaw = lambda t: 2*np.pi*t/140
        c, s = np.cos(yaw(ti)), np.sin(yaw(ti))
        acc = np.column_stack([-k*(c*rn + s*re) + 0.05, -k*(-s*rn + c*re) - 0.02, np.full(ti.size, -9.8)]) + rng.normal(0, 0.05, (ti.size, 3))
        q = np.column_stack([np.cos(yaw(tg)/2), 0*tg, 0*tg, np.sin(yaw(tg)/2)])
        return dict(ti=ti, acc=acc, tg=tg, fix=np.full(tg.size, 3), eph=np.full(tg.size, eph), pn=v*np.sin(psi(tg))/w, pe=-v*np.cos(psi(tg))/w, vn=vn, ve=ve, tq=tg, q=q, tl=np.array([0.0]), landed=np.array([0]), clip=clip)
    a = assess(mk(), True)
    res += [a['fail'] == [], abs(a['fit']['k'] - 0.3) < 0.01, abs(a['fit']['wind'] - 5) < 0.1, a['fit']['r2'] > 0.95, a['fit']['cond'] < 100]
    res += [assess(dict(missing=['mag']))['fail'] == ['U0'], assess(mk(T=200.0))['fail'] == ['U1'], assess(mk(eph=2.5))['fail'] == ['U1'], assess(mk(fg=2.0))['fail'] == ['U2'], assess(mk(fi=100.0))['fail'] == ['U3'],
            assess(mk(v=2.0))['fail'] == ['U4'], assess(mk(clip=3.0))['fail'] == ['U5'], assess(mk(clip=None))['fail'] == []]
    d = mk()
    d['pn'] = d['pn'] + 10.0*(d['tg'] > 150)
    res.append(assess(d)['fail'] == ['U6'])
    d = mk()
    m = (d['ti'] < 100) | (d['ti'] > 100.5)
    d['ti'], d['acc'] = d['ti'][m], d['acc'][m]
    res.append(assess(d)['fail'] == ['U3'])
    d = mk(T=600.0)
    d['fix'] = np.where(abs(d['tg'] - 290) < 1, 2, 3)
    res += [assess(d)['n_win'] == 2, assess(d)['fail'] == []]
    d = mk()
    d['tl'], d['landed'] = np.array([0.0, 100.0]), np.array([0, 1])
    res.append(assess(d)['fail'] == ['U1'])
    R = [dict(half=h, vehicle=f'{h}{i}', fail=[] if i < 20 else ['U1'], t=300.0, v_med=4.0) for h in ('dev', 'test') for i in range(60)]
    e0 = dict(mav_type='Quadrotor', sys_hw='PX4_FMU_V6C', flight_modes=[2], estimator='EKF2', airframe_name='S500', sys_autostart_id=4014, log_date='2026-12-01', vehicle_uuid='a')
    db = [dict(e0, log_id=f'{i:03d}', duration_s=400, log_date='2026-01-01', sys_hw='PX4_FMU_V5', vehicle_uuid=f'p{i}') for i in range(160)]
    db += [dict(e0, log_id='x2', duration_s=500), dict(e0, log_id='x1', duration_s=500), dict(e0, log_id='x3', duration_s=600), dict(e0, log_id='x4', duration_s=700, airframe_name='SIH Quad'), dict(e0, log_id='x5', duration_s=200)]
    v6, v5 = candidates(db, BOARDS['v6'])[0], candidates(db, BOARDS['v5'])[0]
    res += [[e['log_id'] for e in v6['a']] == ['x1', 'x3'], len(v6) == 1, len(v5) == 10]
    res += [report(R, 500)[0], not report(R, 200)[0], not report([dict(r, fail=['U4'] if r['half'] == 'test' else r['fail']) for r in R], 5000)[0], half('x') in ('dev', 'test'), abs(wilson(40, 120)[0] - 0.255) < 0.002]
    print('rp_survey selftest: ' + ('ALL PASS' if all(res) else f'FAIL {[i for i, r in enumerate(res) if not r]}'))
    return 0 if all(res) else 1


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    for a, k in (('--db', {}), ('--out', {}), ('--workers', dict(type=int, default=4)), ('--limit', dict(type=int)), ('--boards', dict(choices=sorted(BOARDS), default='v5')), ('--report', dict(action='store_true')), ('--selftest', dict(action='store_true'))):
        ap.add_argument(a, **k)
    a = ap.parse_args()
    if a.selftest:
        return selftest()
    b = BOARDS[a.boards]
    v, n_old = candidates(load(a.db), b)
    pool = sum(len(x) >= 2 for x in v.values())
    J = sample(v, b)
    print(f'P1 pool {n_old}; candidate logs {sum(map(len, v.values()))}, vehicles {len(v)}, with >= 2 logs {pool} (dev {sum(len(x) >= 2 and half(u) == "dev" for u, x in v.items())}); sample {len(J)} logs', flush=True)
    os.makedirs(a.out, exist_ok=True)
    if not a.report:
        with cf.ProcessPoolExecutor(a.workers) as ex:
            list(ex.map(one, J[:a.limit], [a.out]*len(J[:a.limit])))
        return 0
    R = [json.load(open(os.path.join(a.out, e['log_id'] + '.json'))) for _, _, e in J]
    print('\n'.join(report(R, pool)[1]))
    return 0


if __name__ == '__main__':
    sys.exit(main())
