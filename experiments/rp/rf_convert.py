"""RF stage A (analysis/staged/env/RF_criteria.md Section 5): one public PX4 log -> the sample streams of the replay, on the filters' 200 Hz grid.
  python3 -I rf_convert.py LOG.ulg OUT.mat [--cuts c1 c2 ...]      cuts in s after the first IMU sample (as RF_count.csv)
  python3 -I rf_convert.py --selftest
OUT.mat holds no latitude, longitude, name or date: positions are metres north, east, down of the first fix of the window.
Nothing here depends on a filter, and every sensor stream is causal: a sample never uses data measured after it, except GNSS epochs, which are
interpolated between two fixes and therefore belong to the later of the two (k_last keeps it, the replay cuts on it)."""
import argparse
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rf_count as RC  # noqa: E402
import rp_survey as RP  # noqa: E402

DT, GE = 1/200, 40                     # NUMERIC: the filters' step [s] and GNSS interval in steps (5 Hz, SK8_PX4_PARAMS c.gnss_rate)
GAP = 0.5                              # CHECK: [s] an epoch between two fixes further apart than this has no GNSS sample
DELAY = 0.110                          # [s] SOURCE: PX4 EKF2_GPS_DELAY default 110 ms (module.yaml), used when the flight cannot tell (gnss_delay)
D_MAX, D_LAG, D_GAIN = 0.5, 5, 0.97    # NUMERIC: [s] largest delay tried; velocity change over 5 fixes (1 s); the estimate must lower the mismatch by 3 % against the default
A84, F84 = 6378137.0, 1/298.257223563  # SOURCE: WGS 84

OLD = {0x13: 0x21, 0x16: 0x24, 0x34: 0x36, 0x37: 0x38, 0x3B: 0x3C}              # SOURCE: PX4 drv_sensor.h v1.8.2 (accelerometer types MPU6000, MPU9250, MPU6500, ICM20602, ICM20689) against v1.15.4


def gravity(lat, h):
    """Normal gravity [m/s^2]: Somigliana's formula, free-air correction (WGS 84)."""
    s2 = math.sin(math.radians(lat))**2
    return 9.7803253359*(1 + 0.00193185265241*s2)/math.sqrt(1 - 0.00669437999014*s2)*(1 - 2*h/A84*(1 + F84 + 0.00344978650684 - 2*F84*s2) + 3*(h/A84)**2)


def ned(lat, lon, alt):
    e2 = F84*(2 - F84); s = math.sin(math.radians(lat[0])); w = math.sqrt(1 - e2*s*s)
    return np.vstack([np.radians(lat - lat[0])*(A84*(1 - e2)/w**3 + alt[0]), np.radians(lon - lon[0])*(A84/w + alt[0])*math.cos(math.radians(lat[0])), -(alt - alt[0])])


def resample(t, w, tg):
    """Mean of the rate w over each step (tg[k-1], tg[k]]: the integral is interpolated, so no increment is lost. w[i] holds over (t[i-1], t[i]]."""
    C = np.vstack([np.zeros(w.shape[1]), np.cumsum(w[1:]*np.diff(t)[:, None], 0)])
    I = np.column_stack([np.interp(tg, t, C[:, j]) for j in range(w.shape[1])])
    return np.diff(I, axis=0).T/np.diff(tg)


def gnss_delay(d, a, c):
    """Delay of the logged GNSS velocity against the accelerometer, from the flight before c (the first cut) only: the shift that makes the velocity change over D_LAG
    fixes agree best with the integrated specific force (turned by the vehicle's own logged attitude). -> [s], default when the data cannot tell."""
    m = np.concatenate([[True], np.diff(d['ti']) > 0]) & (d['ti'] >= a - 1) & (d['ti'] <= c); ti, acc = d['ti'][m], d['acc'][m]
    Q = d['q']*np.concatenate([[1.0], np.cumprod(np.where((d['q'][1:]*d['q'][:-1]).sum(1) < 0, -1.0, 1.0))])[:, None]
    w, x, y, z = (lambda q: q/np.linalg.norm(q, axis=0))(np.vstack([np.interp(ti, d['tq'], Q[:, j]) for j in range(4)]))
    an = (1 - 2*(y*y + z*z))*acc[:, 0] + 2*(x*y - w*z)*acc[:, 1] + 2*(x*z + w*y)*acc[:, 2], 2*(x*y + w*z)*acc[:, 0] + (1 - 2*(x*x + z*z))*acc[:, 1] + 2*(y*z - w*x)*acc[:, 2]
    V = [np.concatenate([[0.0], np.cumsum(u[1:]*np.diff(ti))]) for u in an]
    s = (d['tg'] >= a + D_MAX) & (d['tg'] <= c); t, v = d['tg'][s], d['v'][:, s]; L = D_LAG
    rms = lambda tau: math.sqrt(np.mean([np.var((v[j, L:] - v[j, :-L]) - np.diff(np.lib.stride_tricks.sliding_window_view(np.interp(t - tau, ti, V[j]), L + 1)[:, [0, -1]], axis=1)[:, 0]) for j in range(2)]))
    T = np.arange(0, D_MAX + 1e-9, .01); E = np.array([rms(x) for x in T]); i = int(E.argmin())
    return float(T[i]) if E[i] < D_GAIN*rms(DELAY) else DELAY


def mag_sd(d, t0, cut):
    """Spread [deg, standard deviation around the circular mean] of the compass heading (magnetometer sample turned by the vehicle's own logged attitude, declination taken off) against that attitude's yaw,
    from the start of the window to the cut: nothing measured later enters, no filter and no GNSS position either. NaN without a sample."""
    m = (d['tm'] >= t0) & (d['tm'] <= t0 + cut) & np.isfinite(d['zm']).all(1); t = d['tm'][m]; z = d['zm'][m].T
    if not t.size:
        return float('nan')
    j = np.clip(np.searchsorted(d['tq'], t), 1, d['tq'].size - 1); j = j - (t - d['tq'][j - 1] < d['tq'][j] - t); w, x, y, s = (d['q'][j]/np.linalg.norm(d['q'][j], axis=1)[:, None]).T
    a = np.arctan2(2*(x*y + w*s)*z[0] + (1 - 2*(x*x + s*s))*z[1] + 2*(y*s - w*x)*z[2], (1 - 2*(y*y + s*s))*z[0] + 2*(x*y - w*s)*z[1] + 2*(x*s + w*y)*z[2]) - math.atan2(d['B'][1], d['B'][0])
    return float(np.degrees(np.std(np.angle(np.exp(1j*(a - np.angle(np.mean(np.exp(1j*a)))))))))


def streams(d, cuts):
    """d: dict of raw arrays (raw()). -> dict of the replay's streams."""
    a, b = d['window']; s = (d['tg'] >= a - 1e-9) & (d['tg'] <= b + 1e-9)
    tg = d['tg'][s] - d['delay']; keep = np.concatenate([[True], np.diff(tg) > 1e-3]); tg = tg[keep]
    p, v = d['p'][:, s][:, keep], d['v'][:, s][:, keep]; p = p - p[:, :1]
    t0 = tg[0]; n = int(math.floor((tg[-1] - t0)/DT)); grid = t0 + DT*np.arange(n + 1)
    m = np.concatenate([[True], np.diff(d['ti']) > 0]); ti = d['ti'][m]
    out = dict(dt=DT, n=n, gyro=resample(ti, d['gyro'][m], grid), acc=resample(ti, d['acc'][m], grid))      # column k-1 = step k, the interval that ends at k dt
    k = np.arange(0, n + 1, GE); tk = t0 + k*DT; i = np.clip(np.searchsorted(tg, tk, side='left'), 1, tg.size - 1)
    ok = tg[i] - tg[i - 1] <= GAP
    f = (tk - tg[i - 1])/(tg[i] - tg[i - 1])
    out.update(kg=k, zg=np.where(ok, p[:, i - 1] + f*(p[:, i] - p[:, i - 1]), np.nan), zv=np.where(ok, v[:, i - 1] + f*(v[:, i] - v[:, i - 1]), np.nan), t_last=tg[i] - t0)
    for q, t, z in (('b', d['tb'], d['zb'][None, :]), ('m', d['tm'], d['zm'].T)):
        u = np.rint((t - t0)/DT).astype(int); u, j = np.unique(u, return_index=True); w = (u >= 0) & (u <= n) & np.isfinite(z[:, j]).all(0)
        out['k' + q], out['z' + q] = u[w], z[:, j][:, w]
    out['cut'] = np.asarray(cuts, float) - d['delay'] - t0                  # measurement time of the last fix a filter may use, s after step 0
    j = np.clip(np.searchsorted(d['tq'], t0 + k*DT), 1, d['tq'].size - 1); j = j - (t0 + k*DT - d['tq'][j - 1] < d['tq'][j] - t0 - k*DT)
    out['q'] = d['q'][j].T                                                 # the vehicle's own attitude at the GNSS epochs (start values; diagnosis)
    out['mag_sd'] = np.array([mag_sd(d, t0, c) for c in out['cut']])       # RF_criteria.md Section 14
    out.update(g=d['g'], B=d['B'], acc_id=d['acc_id'], delay=d['delay'], tail=np.vstack([tg - t0, p, v]))
    return out


def part(acc_id, yr):
    """PX4 changed the meaning of its device types (drv_sensor.h v1.8-v1.10 against v1.11 on): the id of a log flown before 2021 is written with today's type of the same part; a type
    reused since then (0x13, 0x16, 0x17) that comes from a newer log stays as it is (not in the table of rf_params.m = the noisiest part)."""
    ty = (int(acc_id) >> 16) & 255
    return (int(acc_id) & ~0xFF0000) | (OLD.get(ty, ty) if yr < 2021 else ty) << 16


def wmm(yr):
    """World Magnetic Model of the flight's date (five-year models, NOAA)."""
    return 'wmm/WMM_' + ('2025' if yr >= 2025 else '2020' if yr >= 2020 else '2015v2') + '.COF'


def raw(path):
    from pyulog import ULog
    import datetime
    from pygeomag import GeoMag
    want = ['sensor_combined', 'vehicle_gps_position', 'sensor_gps', 'vehicle_attitude', 'vehicle_local_position', 'vehicle_land_detected', 'vehicle_air_data', 'vehicle_magnetometer', 'vehicle_imu_status', 'sensor_mag', 'sensor_baro', 'sensors_status_imu', 'sensor_selection', 'vehicle_imu']
    U = ULog(path, want); d = {}
    for x in U.data_list:
        d.setdefault((x.name, x.multi_id), x.data)
    get = lambda *n: next((d[(k, i)] for k in n for i in range(8) if (k, i) in d), None)
    s, g, q, ad, mg = get('sensor_combined'), get('vehicle_gps_position', 'sensor_gps'), get('vehicle_attitude'), get('vehicle_air_data'), get('vehicle_magnetometer')
    t0 = float(s['timestamp'][0]); sec = lambda x: (np.asarray(x, float) - t0)*1e-6
    ts = lambda z: sec(z['timestamp_sample']) if 'timestamp_sample' in z and (np.asarray(z['timestamp_sample']) > 0).all() else sec(z['timestamp'])
    deg = 'latitude_deg' in g
    lat, lon, alt = (np.asarray(g['latitude_deg'], float), np.asarray(g['longitude_deg'], float), np.asarray(g['altitude_msl_m'], float)) if deg else (g['lat']*1e-7, g['lon']*1e-7, g['alt']*1e-3)
    C = RC.read(path); r = RP.assess(C)                                    # the usable window, by the counting tool's own code
    air = C['landed'][np.clip(np.searchsorted(C['tl'], C['tg'], side='right') - 1, 0, None)] == 0
    win = next((float(C['tg'][a]), float(C['tg'][b])) for a, b in RP.windows(air & (C['fix'] >= 3) & (C['eph'] <= RP.EPH), C['tg']) if abs(C['tg'][b] - C['tg'][a] - r['t']) < 1e-9)
    i0 = int(np.searchsorted(C['tg'], win[0]))
    utc = np.asarray(g['time_utc_usec'], float); utc = utc[utc > 1.4e15]
    y = datetime.datetime.fromtimestamp(float(np.median(utc))*1e-6, datetime.timezone.utc) if utc.size else datetime.datetime(2026, 1, 1, tzinfo=datetime.timezone.utc)
    yr = y.year + (y.timetuple().tm_yday - 1)/365.25
    B = GeoMag(coefficients_file=wmm(yr)).calculate(glat=float(lat[i0]), glon=float(lon[i0]), alt=float(alt[i0])*1e-3, time=float(np.clip(yr, 2015, 2029.9)))
    P = U.initial_parameters; sel = get('sensors_status_imu'); ids = [int(sel['accel_device_id_primary'][0])] if sel is not None else []
    if not ids and get('sensor_selection') is not None:
        ids = [int(get('sensor_selection')['accel_device_id'][0])]
    if not ids and get('vehicle_imu') is not None:
        ids = [int(get('vehicle_imu')['accel_device_id'][0])]
    if ad is not None:
        tb, zb = ts(ad), np.asarray(ad['baro_alt_meter'], float)
    else:
        bz = get('sensor_baro'); pa = np.asarray(bz['pressure'], float); pa = pa*(100.0 if np.median(pa) < 2000 else 1.0)
        tb, zb = ts(bz), 44330.77*(1 - (pa/101325.0)**0.190263)            # SOURCE: International Standard Atmosphere
    if mg is not None:
        tm, zm = ts(mg), np.column_stack([mg[f'magnetometer_ga[{i}]'] for i in range(3)])*100.0       # gauss -> uT
    else:
        z = get('sensor_mag'); tm, zm = ts(z), np.column_stack([z[c] for c in 'xyz'])*100.0
    return dict(ti=sec(s['timestamp']), gyro=np.column_stack([s[f'gyro_rad[{i}]'] for i in range(3)]).astype(float), acc=np.column_stack([s[f'accelerometer_m_s2[{i}]'] for i in range(3)]).astype(float),
                tg=C['tg'], p=ned(np.asarray(lat, float), np.asarray(lon, float), np.asarray(alt, float)), v=np.vstack([g['vel_n_m_s'], g['vel_e_m_s'], g['vel_d_m_s']]).astype(float), window=win,
                tb=tb, zb=zb, tm=tm, zm=zm, tq=ts(q), q=np.column_stack([q[f'q[{i}]'] for i in range(4)]).astype(float), delay=DELAY, delay_px4=float(P.get('EKF2_GPS_DELAY', DELAY*1e3))*1e-3,
                g=gravity(float(lat[i0]), float(alt[i0])), B=np.array([B.x, B.y, B.z])*1e-3, acc_id=float(part(ids[0], yr)) if ids else 0.0)


def selftest():
    t = np.sort(np.arange(0, 100, .0049) + np.random.default_rng(1).uniform(-1e-3, 1e-3, 20409)); res = []
    dt = np.diff(t, prepend=t[0] - .005); w = np.column_stack([(np.cos(t - dt) - np.cos(t))/dt, np.cos(3*t), 0*t + 2]); tk = np.arange(1, 99, DT); r = resample(t, w, tk)
    res += [np.abs(np.cumsum(r[0])*DT - (np.cos(tk[0]) - np.cos(tk[1:]))).max() < 2e-5, abs(r[2] - 2).max() < 1e-9, r.shape[1] == tk.size - 1]
    tg = np.arange(0, 95, .2) + 1.03
    d = dict(ti=t, gyro=w, acc=w, tg=tg + .11, delay=.11, window=(tg[0] + .11, tg[-1] + .11), p=np.vstack([3*tg, 0*tg + 5, tg**2]), v=np.vstack([0*tg + 3, 0*tg, 2*tg]), tb=tg, zb=tg*1., tm=tg, zm=np.column_stack([tg, tg, tg]),
             tq=t, q=np.column_stack([t, t, t, t]), g=9.8, B=np.zeros(3), acc_id=1.)
    o = streams(d, [50.0]); tt = o['kg']*DT
    res += [np.nanmax(np.abs(o['zg'][0] - 3*tt)) < 1e-9, abs(o['cut'][0] - (50 - .11 - 1.03)) < 1e-9, (o['t_last'] >= tt - 1e-9).all() and (o['t_last'] - tt).max() < .2 + 1e-6, np.nanmax(np.abs(o['zv'][2] - 2*(tt + 1.03))) < 1e-9]
    res += [np.abs(o['zb'][0] - (o['kb']*DT + 1.03)).max() < DT/2 + 1e-9, np.abs(o['q'][0] - (tt + 1.03)).max() < .004, np.abs(np.cumsum(o['gyro'][2])[-1]*DT - 2*o['n']*DT) < 1e-9]
    x = streams(dict(d, **{k: d[k][..., (tg < 40) | (tg > 40.8)] for k in ('tg', 'p', 'v')}), [50.0]); nm = np.isnan(x['zg'][0]); res += [nm.sum() in (4, 5), not nm[0]]
    res += [abs(gravity(45, 0) - 9.80620) < 1e-4, abs(gravity(0, 0) - 9.78033) < 1e-4, abs(ned(np.array([47., 47.001]), np.array([8., 8.]), np.array([0., 0.]))[0, 1] - 111.18) < .05, abs(ned(np.array([47., 47.]), np.array([8., 8.001]), np.array([0., 0.]))[1, 1] - 76.06) < .05]
    h = .3*np.sin(.4*t) + .1*np.sin(1.7*t); vel = lambda x: np.vstack([5*np.sin(.3*x), 3*np.cos(.5*x), 0*x]); c, y = np.cos(h), np.sin(h); ax, ay = (np.diff(vel(t)[j], prepend=0)/dt for j in (0, 1)); ax[0] = ay[0] = 0
    D = dict(d, acc=np.column_stack([c*ax + y*ay, -y*ax + c*ay, 0*t - 9.8]) + np.random.default_rng(2).normal(0, .1, (t.size, 3)), q=np.column_stack([np.cos(h/2), 0*t, 0*t, np.sin(h/2)]), tq=t, v=vel(tg - .23), tg=tg)
    res += [abs(gnss_delay(D, tg[0], 80.) - .23) < .011, gnss_delay(dict(D, v=0*D['v'] + np.random.default_rng(3).normal(0, .1, D['v'].shape), acc=0*D['acc'] + [0, 0, -9.8]), tg[0], 80.) == DELAY]
    e = np.radians(8)*np.sqrt(2)*np.sin(2.1*t); f = h - e + .7; Bm = np.array([20., 5., 40.]); f0 = math.atan2(5, 20); H = math.hypot(20, 5)      # field seen in the body frame of a level vehicle with yaw h, turned by a constant 0.7 rad and a swing of 8 deg
    M = dict(D, B=Bm, tm=t, zm=np.column_stack([H*np.cos(f0 - f), H*np.sin(f0 - f), 0*t + 40])); bad = t > 60; Y = dict(M, zm=np.where(bad[:, None], 1e3, M['zm']))
    res += [abs(mag_sd(M, 1., 50.) - 8) < .3, mag_sd(M, 1., 50.) == mag_sd(Y, 1., 50.), mag_sd(Y, 1., 90.) > 20, math.isnan(mag_sd(dict(M, tm=t + 1e4), 1., 50.)), streams(M, [50., 60.])['mag_sd'].shape == (2,)]
    res += [part(0x340000 | 21, 2018.) == (0x360000 | 21), part(0x340000 | 21, 2025.) == (0x340000 | 21), part(0x370001, 2019.9) == 0x380001, part(0x410102, 2018.) == 0x410102]
    print('rf_convert selftest: ' + (f'ALL PASS ({len(res)})' if all(res) else f'FAIL {[i for i, r in enumerate(res) if not r]}'))
    return 0 if all(res) else 1


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('log', nargs='?'); ap.add_argument('out', nargs='?'); ap.add_argument('--cuts', type=float, nargs='*', default=[]); ap.add_argument('--selftest', action='store_true')
    a = ap.parse_args()
    if a.selftest:
        return selftest()
    from scipy.io import savemat
    d = raw(a.log); d['delay'] = gnss_delay(d, d['window'][0], min(a.cuts) if a.cuts else d['window'][1]); o = streams(d, a.cuts); savemat(a.out, o, do_compression=True)
    print(f'{os.path.basename(a.out)}: {o["n"]*DT:.0f} s, {int(np.isfinite(o["zg"][0]).sum())} GNSS epochs, {o["kb"].size} baro, {o["km"].size} mag, GNSS delay {o["delay"]*1e3:.0f} ms (parameter {d["delay_px4"]*1e3:.0f}), cuts {np.round(o["cut"], 1)}')
    return 0


if __name__ == '__main__':
    sys.exit(main())
