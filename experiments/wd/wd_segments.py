"""Stage WD (analysis/staged/env/WD_plan.md): cut measured 20 Hz wind into flight segments.

A segment is SEG_S s of contiguous 3D wind (toward north, toward east, down; m/s; the 3D simulator is where the
official results come from, PLAN_v5). The segments of a day do not overlap and start at RANDOM points (the advisor,
2026-11-28: random starting points spread over the whole record; the user: "gộp cả 2", random but non-overlapping):
as many as fit (floor(day / SEG_S)), the day's slack spread at random between them, the draw seeded per source and
day (SEG_SEED + crc32('<source>_<day>'), recorded per segment). Quality filter (fixed before any flight): at least VALID_MIN valid samples,
no run of invalid samples longer than GAP_MAX_S. Per segment, from the wind only: mean speed at the sensor and at
the 20 m flight altitude (P1 rule R2), the standard deviation of the speed, the turbulence intensity, the mean
direction toward which the air moves, the start time (UTC), day or night (local solar time from the site's
longitude, 06-18 h = day), and the class (P1 rule R1 at 20 m).

Sources:
  wfip2 <station> <sonic> <height m> <yyyymmdd> <raw dir> <out dir> [--s8] [--days FILE]
      WFIP2 met.<station>.00 RM Young 81000 files (WFIP2_CONVERT format), fetched from the Wind Data Hub
      (account from WDH_USER / WDH_PASS); the day's side comes from data/wfip2_days.csv (the z21 R4 split,
      shared by all stations); test days are refused without --s8 (day_guard.py). Raw files are deleted after conversion.
  asit <sonic_20_min_Tower.tar> <work dir> <out dir> [--s8] [--days FILE]
      ASIT offshore tower (Zenodo 12802958, CC BY 4.0), 20-min files of the 20 Hz sonic. Each file holds the
      streamwise speed WITH its mean and trend ('streamwise'), the rotated and DETRENDED components ('uRot1'; the
      cross-stream one is used) and the file's mean direction the wind comes from ('wdir1', deg). Rebuilt per file
      as streamwise along the mean direction plus the cross-stream fluctuation across it; so within a file the
      direction is constant up to the fluctuation and it steps at file boundaries (a limitation, stated in
      WD_plan.md). File time: 'yday' is the file's middle (checked on 2019-10-16). Days and sides from
      data/asit_days.csv; test days refused without --s8. Extracted files are deleted.
  csv <source> <site lon deg> <height m> <yyyymmdd> <day csv> <out dir> [<split>] [--s8] [--days FILE]
      an already converted day (n_toward, e_toward, down, valid at 20 Hz; or n, e, valid: down set to 0). The split comes
      from the day list (day_guard.py); a <split> argument that disagrees with it is an error.
Flags (all modes, S7_data_criteria.md T2): --s8 = the explicit S8 flag, test days only (without it test days raise
TestDayError before any network or file access); --days FILE = one day per line (yyyymmdd or yyyy-mm-dd, '#' comments),
only these days are processed, each is guard-checked. A day whose <source>_<day>.mat and segments.csv rows exist is skipped.
Output per day: <out dir>/<source>_<yyyymmdd>.mat (int16 cm/s, segments x 3 x samples: north, east, down; scipy v5
MAT, readable by MATLAB) and rows appended to <out dir>/segments.csv.
"""
import csv
import glob
import math
import os
import sys
import zlib

import numpy as np
import scipy.io

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, '..', 'p1'))
sys.path.insert(0, HERE)
import day_guard  # noqa: E402
from wind_classify import ALPHA, Z_FLY, cls  # noqa: E402  R1 classes at 20 m, R2 profile exponent

FS = 20.0                 # [Hz] SOURCE: the sonics' rate (RM Young 81000 / Gill WindMaster at 20 Hz)
SEG_S = 1600.0            # [s] CHECK: NM mission wind draw (t_loss <= 600 s + T_extra 1000 s, nm_cells)
VALID_MIN = 0.99          # [-] CHECK: WD_plan.md section 3
GAP_MAX_S = 1.0           # [s] CHECK: WD_plan.md section 3
SEG_SEED = 20261128       # [-] CHECK: base seed of the random segment starts (WD_plan.md section 3)
WFIP2_LON = {'z18': -120.6, 'z21': -120.651, 'z23': -120.6}   # [deg] site longitude for local solar time
# z21 from data/README_wind.md; z18 / z23: Columbia Basin sites, about -120.6 (only used for day / night, +/- 1 min)
FIELDS = ['source', 'day', 'seg', 'start_sample', 'start_utc_s', 'seed', 'height_m', 'u_mean_sensor', 'u_mean_20m', 'sigma_u', 'sigma_w', 'ti',
          'dir_toward_deg', 'valid_frac', 'max_gap_s', 'daylight', 'class', 'ok', 'split']


def longest_run(bad):
    best = run = 0
    for b in bad:
        run = run + 1 if b else 0
        best = max(best, run)
    return best


def starts(n_day, source, day):
    """Random non-overlapping segment starts (samples): k = floor(n_day / n) segments, the slack n_day - k n spread
    at random before, between and after them (sorted uniform cut points), seeded per source and day."""
    n = int(SEG_S*FS)
    k = n_day//n
    seed = SEG_SEED + zlib.crc32(('%s_%s' % (source, day)).encode()) % 1000000
    rng = np.random.default_rng(seed)
    off = np.sort(rng.integers(0, n_day - k*n + 1, size=k))
    return [int(i*n + o) for i, o in enumerate(off)], seed


def cut(a, source, day, lon, z, split, t_first=0.0):
    n = int(SEG_S*FS)
    st, seed = starts(a.shape[0], source, day)
    rows, segs = [], []
    for i, k0 in enumerate(st):
        s = a[k0:k0 + n]
        w, ok = s[:, :3], s[:, 3] > 0
        spd = np.hypot(w[:, 0], w[:, 1])
        um = float(spd.mean())
        t0 = t_first + k0/FS
        solar = (t0 + SEG_S/2)/3600.0 + lon/15.0
        mean_w = w[:, :2].mean(axis=0)
        r = {'source': source, 'day': day, 'seg': i, 'start_sample': k0, 'start_utc_s': t0, 'seed': seed, 'height_m': z,
             'u_mean_sensor': um, 'u_mean_20m': um*(Z_FLY/z)**ALPHA, 'sigma_u': float(spd.std()),
             'sigma_w': float(w[:, 2].std()),
             'ti': float(spd.std()/um) if um > 0 else float('nan'),
             'dir_toward_deg': math.degrees(math.atan2(mean_w[1], mean_w[0])) % 360.0,
             'valid_frac': float(ok.mean()), 'max_gap_s': longest_run(~ok)/FS,
             'daylight': int(6.0 <= solar % 24.0 < 18.0), 'split': split}
        r['class'] = cls(r['u_mean_20m'], ALPHA)
        r['ok'] = int(r['valid_frac'] >= VALID_MIN and r['max_gap_s'] <= GAP_MAX_S)
        rows.append(r)
        segs.append(np.round(w.T*100).astype(np.int16))
    return rows, (np.stack(segs) if segs else np.zeros((0, 3, n), np.int16))


def done(out, source, day):
    """True if the day was finished: its .mat exists and segments.csv holds its rows (the .mat is written first, atomically)."""
    tab = os.path.join(out, 'segments.csv')
    if not (os.path.exists(os.path.join(out, '%s_%s.mat' % (source, day))) and os.path.exists(tab)):
        return False
    with open(tab, newline='') as f:
        return any(r['source'] == source and r['day'] == day for r in csv.DictReader(f))


def write(out, source, day, rows, segs):
    os.makedirs(out, exist_ok=True)
    fin = os.path.join(out, '%s_%s.mat' % (source, day))
    with open(fin + '.part', 'wb') as g:           # a crash leaves no half-written .mat under the final name
        scipy.io.savemat(g, {'segs_cms': segs, 'fs': FS, 'seg_s': SEG_S, 'components': 'north east down (toward)'},
                         do_compression=True)
    os.replace(fin + '.part', fin)
    tab = os.path.join(out, 'segments.csv')
    new = not os.path.exists(tab)
    with open(tab, 'a', newline='') as f:
        w = csv.DictWriter(f, FIELDS)
        if new:
            w.writeheader()
        for r in rows:
            w.writerow({k: ('%.4f' % r[k]) if isinstance(r[k], float) else r[k] for k in FIELDS})
    print('%s %s: %d segments, %d pass the quality filter' % (source, day, len(rows), sum(r['ok'] for r in rows)))


def wfip2_read(path):
    """One RM Young 81000 15-min .dat file (WFIP2_CONVERT's format): record number, (toward north, toward east,
    down) and valid. +u = wind from the east, +v = from the north, +w = upward (instrument convention), so the air
    moves toward north at -v, toward east at -u, down at -w."""
    rec, x, ok = [], [], []
    for line in open(path, errors='replace'):
        p = line.strip().split(',')
        if len(p) < 12:
            continue
        try:
            r = int(float(p[7]))
        except ValueError:
            continue
        try:
            u, v, w = float(p[8]), float(p[9]), float(p[10])
            good = all(abs(abs(q) - 99.99) > 1e-9 for q in (u, v, w))
        except ValueError:
            u = v = w = np.nan
            good = False
        rec.append(r)
        x.append((-v, -u, -w))
        ok.append(good)
    return np.array(rec), np.array(x, float).reshape(-1, 3), np.array(ok, bool)


def wfip2_day(files):
    R, X, K = [], [], []
    for f in sorted(files):
        r, x, k = wfip2_read(f)
        R.append(r), X.append(x), K.append(k)
    rec, x, ok = np.concatenate(R), np.vstack(X), np.concatenate(K)
    n = rec[-1] - rec[0] + 1
    full = np.full((n, 3), np.nan)
    valid = np.zeros(n, bool)
    full[rec - rec[0]] = x
    valid[rec - rec[0]] = ok
    t = np.arange(n)
    full = np.column_stack([np.interp(t, t[valid], full[valid, j]) for j in range(3)])
    return np.column_stack([full, valid])


def wfip2_split(day):
    return day_guard.split_table('wfip2').get(day_guard.norm_day(day))


def wfip2(station, sonic, z, day, raw, out, s8=False):
    day = day_guard.norm_day(day)
    split = day_guard.check_day('wfip2', day, s8)       # first: before any network access (B3)
    src = 'wfip2_%s_%s' % (station, sonic)
    if done(out, src, day):
        print('%s %s: already built, skipped' % (station, day))
        return
    import base64
    from doe_dap_dl import DAP
    a = DAP('wdh.energy.gov', confirm_downloads=False)
    tok = base64.b64encode(('%s:%s' % (os.environ['WDH_USER'], os.environ['WDH_PASS'])).encode()).decode()
    a._auth = {'Authorization': 'Basic ' + tok}
    rd = os.path.join(raw, station, day)
    os.makedirs(rd, exist_ok=True)
    q = {'Dataset': 'wfip2/met.%s.00' % station, 'date_time': {'between': [day + '000000', day + '235959']},
         'file_type': 'dat', 'ext1': sonic}
    n_hub = len(a.search(q) or [])
    for _ in range(4):                  # network retries: files already there are skipped
        try:
            a.download_search(q, path=rd)
        except Exception as e:
            print('retry', str(e)[:80])
        if len(glob.glob(os.path.join(rd, '**', '*.%s.dat' % sonic), recursive=True)) >= n_hub:
            break
    files = glob.glob(os.path.join(rd, '**', '*.%s.dat' % sonic), recursive=True)
    assert len(files) == n_hub, '%s %s: %d of %d files fetched' % (station, day, len(files), n_hub)
    for f in files:
        os.replace(f, os.path.join(rd, os.path.basename(f)))
    hms = sorted(os.path.basename(f).split('.')[4] for f in files)[0]
    t_first = int(hms[:2])*3600 + int(hms[2:4])*60 + int(hms[4:6])
    a_day = wfip2_day(glob.glob(os.path.join(rd, '*.%s.dat' % sonic)))
    print('%s %s: %d files, %d samples, %d invalid' % (station, day, len(files), a_day.shape[0],
                                                      int((a_day[:, 3] == 0).sum())))
    for f in glob.glob(os.path.join(rd, '**', '*'), recursive=True):
        if os.path.isfile(f):
            os.remove(f)
    rows, segs = cut(a_day, src, day, WFIP2_LON[station], z, split, t_first)
    write(out, src, day, rows, segs)


ASIT_LON = -70.567        # [deg] ASIT tower, south of Martha's Vineyard (for local solar time only)
ASIT_Z = 21.0             # [m] sonic height above mean sea level (dataset description)


def asit(tar, work, out, s8=False, days_file=None):
    import datetime
    import tarfile
    import zipfile
    splits = day_guard.split_table('asit')
    days = day_guard.select_days('asit', days_file, s8)       # guard-checked before the tar is opened
    days = [d for d in days if not done(out, 'asit', d)]
    print('asit: %d days to build' % len(days))
    if not days:
        return
    T = tarfile.open(tar)
    names = [m for m in T.getmembers() if m.isfile()]
    for d in days:
        r = {'day': day_guard.iso_day(d), 'split': splits[d]}
        dt = datetime.date.fromisoformat(r['day'])
        key = '%d%03d' % (dt.year, dt.timetuple().tm_yday)
        mem = [m for m in names if os.path.basename(m.name).startswith(key)]
        n = int(86400*FS)
        w = np.zeros((n, 3))
        ok = np.zeros(n, bool)
        for m in mem:
            T.extract(m, work, filter='data')
            p = os.path.join(work, m.name)
            if p.endswith('.zip'):
                with zipfile.ZipFile(p) as z:
                    inner = z.namelist()[0]
                    z.extract(inner, os.path.dirname(p))
                os.remove(p)
                p = os.path.join(os.path.dirname(p), inner)
            d = scipy.io.loadmat(p, squeeze_me=True)
            os.remove(p)
            th = math.radians(float(d['wdir1']) + 180.0)     # direction toward which the air moves
            es = np.array([math.cos(th), math.sin(th)])       # (north, east)
            ec = np.array([-math.sin(th), math.cos(th)])
            sw = np.asarray(d['streamwise'], float).ravel()
            cr = np.asarray(d['uRot1'], float)
            if cr.ndim != 2 or cr.shape[0] != sw.size or sw.size < 100:
                print('asit %s: %s has no usable series, left invalid' % (r['day'], os.path.basename(m.name)))
                continue
            vz = -cr[:, 2]                                  # detrended vertical, up -> down
            cr = cr[:, 1]
            k0 = int(round(((float(d['yday']) % 1.0)*86400.0 - 600.0)*FS))
            k = np.arange(sw.size) + k0
            g = (k >= 0) & (k < n) & np.isfinite(sw) & np.isfinite(cr) & np.isfinite(vz)
            w[k[g], :2] = np.outer(sw[g], es) + np.outer(cr[g], ec)
            w[k[g], 2] = vz[g]
            ok[k[g]] = True
        if not ok.any():
            print('asit %s: no file' % r['day'])
            continue
        t = np.arange(n)
        for j in range(3):
            w[:, j] = np.interp(t, t[ok], w[ok, j])
        rows, segs = cut(np.column_stack([w, ok]), 'asit', r['day'].replace('-', ''), ASIT_LON, ASIT_Z, r['split'])
        write(out, 'asit', r['day'].replace('-', ''), rows, segs)


def parse_flags(argv):
    """Strip --s8 and --days FILE from argv; --test is gone (it is --s8 now, and reads test days only)."""
    args, s8, days = [], False, None
    i = 0
    while i < len(argv):
        if argv[i] == '--s8':
            s8 = True
        elif argv[i] == '--days':
            i += 1
            days = argv[i]
        elif argv[i] == '--test':
            raise SystemExit('--test was replaced by --s8 (test days only); see S7_data_criteria.md T2')
        else:
            args.append(argv[i])
        i += 1
    return args, s8, days


def single_day_ok(source, day, s8, days_file):
    """Guard for the single-day modes; with --days the day must also be in the file (else it is filtered out)."""
    split = day_guard.check_day(source, day, s8)
    if days_file is not None:
        if day_guard.norm_day(day) not in day_guard.select_days(source, days_file, s8):
            print('%s %s: not in the --days file, skipped' % (source, day))
            return None
    return split


if __name__ == '__main__':
    argv, S8, DAYS = parse_flags(sys.argv[1:])
    if argv[0] == 'wfip2':
        if single_day_ok('wfip2', argv[4], S8, DAYS) is not None:
            wfip2(argv[1], argv[2], float(argv[3]), argv[4], argv[5], argv[6], S8)
    elif argv[0] == 'asit':
        asit(argv[1], argv[2], argv[3], S8, DAYS)
    elif argv[0] == 'csv':
        split = single_day_ok(argv[1], argv[4], S8, DAYS)
        if split is not None:
            if len(argv) > 7 and argv[7] != split:
                raise SystemExit('split argument %r disagrees with the day list (%r)' % (argv[7], split))
            day = day_guard.norm_day(argv[4])
            if done(argv[6], argv[1], day):
                print('%s %s: already built, skipped' % (argv[1], day))
            else:
                a = np.loadtxt(argv[5], delimiter=',')
                if a.shape[1] == 3:                 # horizontal-only source (e.g. the MoTUS CSVs): down set to 0
                    a = np.column_stack([a[:, :2], np.zeros(a.shape[0]), a[:, 2]])
                rows, segs = cut(a, argv[1], day, float(argv[2]), float(argv[3]), split)
                write(argv[6], argv[1], day, rows, segs)
