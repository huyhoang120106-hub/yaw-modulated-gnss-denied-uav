"""Stage HOP0 (analysis/staged/mag/HOP0_criteria.md): pure-IMU drift after a rest, on public Pixhawk 4 logs.
Usage: python3 -I hop0_px4logs.py <dbinfo.json(.gz)> <work dir> [n_logs]
Writes <work dir>/hop0_logs.csv and prints the verdict."""
import csv
import gzip
import json
import os
import random
import sys
import urllib.request

import numpy as np
from pyulog import ULog

SEED_SAMPLE = 92953     # CHECK
N_LOGS = 80             # CHECK
MAX_MB = 150            # CHECK
REST = (4.0, 0.5)       # CHECK [s] rest window before liftoff
T_EVAL = (10.0, 20.0, 30.0)  # CHECK [s] after liftoff
G0 = 9.80665            # SOURCE: standard gravity
W_E = 7.2921150e-5      # SOURCE: WGS-84 Earth rotation rate [rad/s]


def eligible(x):
    return (x.get('mav_type') == 'Quadrotor' and x.get('sys_hw') == 'PX4_FMU_V5'
            and 120 <= (x.get('duration_s') or 0) <= 3600)


def topic(u, name):
    for d in u.data_list:
        if d.name == name and d.multi_id == 0:
            return d.data
    return None


def qmul(a, b):
    w1, x1, y1, z1 = a
    w2, x2, y2, z2 = b
    return np.array([w1*w2 - x1*x2 - y1*y2 - z1*z2, w1*x2 + x1*w2 + y1*z2 - z1*y2,
                     w1*y2 - x1*z2 + y1*w2 + z1*x2, w1*z2 + x1*y2 - y1*x2 + z1*w2])


def q2R(q):
    w, x, y, z = q
    return np.array([[1 - 2*(y*y + z*z), 2*(x*y - w*z), 2*(x*z + w*y)],
                     [2*(x*y + w*z), 1 - 2*(x*x + z*z), 2*(y*z - w*x)],
                     [2*(x*z - w*y), 2*(y*z + w*x), 1 - 2*(x*x + y*y)]])


def euler2q(r, p, y):
    cr, sr, cp, sp, cy, sy = np.cos(r/2), np.sin(r/2), np.cos(p/2), np.sin(p/2), np.cos(y/2), np.sin(y/2)
    return np.array([cr*cp*cy + sr*sp*sy, sr*cp*cy - cr*sp*sy, cr*sp*cy + sr*cp*sy, cr*cp*sy - sr*sp*cy])


def measure(path):
    u = ULog(path, ['sensor_combined', 'vehicle_land_detected', 'vehicle_local_position', 'vehicle_attitude',
                    'vehicle_global_position'])
    sc, ld, lp, att = (topic(u, n) for n in ('sensor_combined', 'vehicle_land_detected', 'vehicle_local_position',
                                             'vehicle_attitude'))
    if any(v is None for v in (sc, ld, lp, att)) or 'landed' not in ld:
        return None
    lt, lv = ld['timestamp'], ld['landed']
    lifts = np.flatnonzero((lv[:-1] == 1) & (lv[1:] == 0)) + 1
    gp = topic(u, 'vehicle_global_position')
    lat = np.deg2rad(np.median(gp['lat'])) if gp is not None and 'lat' in gp else np.deg2rad(45.0)
    for k in lifts:
        t_lift = lt[k]
        k0 = k - 1
        while k0 > 0 and lv[k0 - 1] == 1:
            k0 -= 1
        if k == 0 or t_lift - lt[k0] < REST[0] * 1e6:     # landed for at least the rest window
            continue
        ok = (lp['xy_valid'] > 0) & (lp['timestamp'] > t_lift - REST[0] * 1e6) & \
             (lp['timestamp'] < t_lift + (T_EVAL[-1] + 1) * 1e6)
        if ok.sum() < 50 or lp['timestamp'][ok][-1] < t_lift + T_EVAL[-1] * 1e6:
            continue
        ts = sc['timestamp']
        rest = (ts >= t_lift - REST[0] * 1e6) & (ts <= t_lift - REST[1] * 1e6)
        if rest.sum() < 50:
            continue
        acc = np.c_[[sc['accelerometer_m_s2[%d]' % i] for i in range(3)]].T
        gyr = np.c_[[sc['gyro_rad[%d]' % i] for i in range(3)]].T
        f0 = acc[rest].mean(0)
        roll = np.arctan2(-f0[1], -f0[2])
        pitch = np.arctan2(f0[0], np.hypot(f0[1], f0[2]))
        ia = np.searchsorted(att['timestamp'], t_lift - REST[1] * 1e6)
        qa = np.array([att['q[%d]' % i][min(ia, len(att['timestamp']) - 1)] for i in range(4)])
        yaw = np.arctan2(2*(qa[0]*qa[3] + qa[1]*qa[2]), 1 - 2*(qa[2]**2 + qa[3]**2))
        q = euler2q(roll, pitch, yaw)
        R = q2R(q)
        we_n = W_E * np.array([np.cos(lat), 0.0, -np.sin(lat)])
        bg = gyr[rest].mean(0) - R.T @ we_n
        i0 = np.searchsorted(ts, t_lift - REST[1] * 1e6)
        i1 = np.searchsorted(ts, t_lift + (T_EVAL[-1] + 0.5) * 1e6)
        jl = np.searchsorted(lp['timestamp'], t_lift - REST[1] * 1e6)
        p = np.array([lp['x'][jl], lp['y'][jl], lp['z'][jl]], float)
        p_ref0 = p.copy()
        v = np.zeros(3)
        g = np.array([0.0, 0.0, G0])
        out_t, out_p = [], []
        for i in range(i0, i1):
            dt = (ts[i + 1] - ts[i]) * 1e-6 if i + 1 < len(ts) else 0.0
            if dt <= 0 or dt > 0.05:
                continue
            w = gyr[i] - bg - q2R(q).T @ we_n
            ang = np.linalg.norm(w) * dt
            dq = np.r_[np.cos(ang/2), (np.sin(ang/2) / np.linalg.norm(w)) * w] if ang > 0 else np.r_[1.0, 0, 0, 0]
            a_n = q2R(q) @ acc[i] + g
            q = qmul(q, dq)
            q /= np.linalg.norm(q)
            p = p + v * dt + 0.5 * a_n * dt * dt
            v = v + a_n * dt
            out_t.append(ts[i + 1])
            out_p.append(p.copy())
        out_t, out_p = np.array(out_t), np.array(out_p)
        row = {}
        for te in T_EVAL:
            tt = t_lift + te * 1e6
            ii = np.searchsorted(out_t, tt)
            jj = np.searchsorted(lp['timestamp'], tt)
            if ii >= len(out_t) or jj >= len(lp['timestamp']):
                return None
            ref = np.array([lp['x'][jj], lp['y'][jj]])
            row['err%d' % te] = float(np.hypot(*(out_p[ii, :2] - ref)))
            row['dist%d' % te] = float(np.hypot(*(ref - p_ref0[:2])))
        row['tilt_rest_deg'] = float(np.rad2deg(np.hypot(roll, pitch)))
        return row
    return None


def main():
    db, work = sys.argv[1], sys.argv[2]
    n = int(sys.argv[3]) if len(sys.argv) > 3 else N_LOGS
    os.makedirs(work, exist_ok=True)
    op = gzip.open if open(db, 'rb').read(2) == b'\x1f\x8b' else open
    d = json.load(op(db, 'rt'))
    ids = sorted(x['log_id'] for x in d if eligible(x))
    url = {x['log_id']: x.get('download_url') for x in d}
    res = []
    for k, lid in enumerate(random.Random(SEED_SAMPLE).sample(ids, n)):
        row = dict(log_id=lid, status='ok')
        f = os.path.join(work, lid + '.ulg')
        try:
            req = urllib.request.urlopen(url[lid] or 'https://review.px4.io/download?log=' + lid, timeout=120)
            if int(req.headers.get('Content-Length') or 0) > MAX_MB * 1e6:
                row['status'] = 'too_big'
            else:
                with open(f, 'wb') as fh:
                    fh.write(req.read())
                r = measure(f)
                row.update(r if r is not None else dict(status='no_liftoff'))
        except Exception as e:      # noqa: BLE001  (counted, not hidden)
            row['status'] = 'error:' + type(e).__name__
        finally:
            if os.path.exists(f):
                os.remove(f)
        res.append(row)
        print(k + 1, lid, row['status'], row.get('err10'), row.get('err20'), row.get('dist20'), flush=True)
    keys = sorted({k for r in res for k in r})
    with open(os.path.join(work, 'hop0_logs.csv'), 'w', newline='') as fh:
        w = csv.DictWriter(fh, keys)
        w.writeheader()
        w.writerows(res)
    ok = [r for r in res if 'err20' in r]
    print('logs %d, used %d' % (len(res), len(ok)))
    if not ok:
        print('VERDICT: no usable log')
        return
    for te in T_EVAL:
        e = np.array([r['err%d' % te] for r in ok])
        dd = np.array([r['dist%d' % te] for r in ok])
        print('t %2d s: error median %.1f m, p80 %.1f m; distance travelled median %.1f m' % (
            te, np.median(e), np.percentile(e, 80), np.median(dd)))
    e20 = np.array([r['err20'] for r in ok])
    med, p80 = np.median(e20), np.percentile(e20, 80)
    print('VERDICT:', 'GO' if (med <= 5 and p80 <= 10) else ('WEAK' if med <= 10 else 'NO-GO'))


if __name__ == '__main__':
    main()
