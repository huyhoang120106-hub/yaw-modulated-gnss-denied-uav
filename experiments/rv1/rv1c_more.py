"""Stage RV1c (analysis/staged/env/RV1c_criteria.md): more Pixhawk 4 vehicles, with the RV1 statistic and the
RV1b health rules in one pass. Usage: python3 -I rv1c_more.py <dbinfo.json> <B2a_screened.md> <out dir>
Same candidates and vehicle order as RV1 (random.Random(92183), one log per vehicle, B2a vehicles out);
the first N_SKIP vehicles of that order (the 62 RV1 downloads) are skipped; stops at N_TARGET eligible
logs or N_DL_MAX downloads. Each log: RV1's eligibility and sigma (rv1_measure.measure), then RV1b's
H1 / H2 (rv1b_health.health); summary <out>/<log_id>.json; the log is deleted. Resumable.
"""
import gzip
import json
import os
import random
import re
import sys
import time
import urllib.request

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rv1_measure as M   # noqa: E402
import rv1b_health as H   # noqa: E402

N_SKIP = 62            # CHECK: vehicles downloaded by RV1 (RV1.md: 62 downloads)
N_TARGET = 40          # CHECK: new eligible logs wanted
N_DL_MAX = 150         # CHECK: download limit


def main(db_path, b2a_md, out):
    os.makedirs(out, exist_ok=True)
    raw = open(db_path, 'rb').read()
    if raw[:2] == b'\x1f\x8b':
        raw = gzip.decompress(raw)
    db = json.loads(raw)
    b2a = set(re.findall(r'^\| ([0-9a-f]{20,}) \|', open(b2a_md).read(), re.M))
    c = [e for e in db if e.get('mav_type') == 'Quadrotor' and e.get('sys_hw') == 'PX4_FMU_V5'
         and 'SITL' not in str(e.get('sys_hw')) and 'HIL' not in str(e.get('airframe_name'))
         and (e.get('duration_s') or 0) >= M.MIN_DUR and M.GPS_MODES & set(e.get('flight_modes') or [])
         and e.get('vehicle_uuid') and e['vehicle_uuid'] not in b2a]
    by = {}
    for e in c:
        by.setdefault(e['vehicle_uuid'], []).append(e)
    vs = sorted(by)
    random.Random(M.SEED).shuffle(vs)
    order = [sorted(by[v], key=lambda e: (str(e.get('log_date')), e['log_id']))[0] for v in vs][N_SKIP:]
    print('vehicles %d; skipping the first %d (RV1)' % (len(vs), N_SKIP), flush=True)
    n_dl = n_ok = 0
    for e in order:
        if n_ok >= N_TARGET or n_dl >= N_DL_MAX:
            break
        dst = os.path.join(out, e['log_id'] + '.json')
        if os.path.exists(dst):
            n_dl += 1
            n_ok += bool(json.load(open(dst)).get('eligible'))
            continue
        tmp = os.path.join(out, '_tmp.ulg')
        r = {'log_id': e['log_id'], 'eligible': False}
        try:
            req = urllib.request.urlopen(e['download_url'], timeout=600)
            size = float(req.headers.get('Content-Length') or 0)
            if size > M.MAX_BYTES:
                r['note'] = 'skipped: %.0f MB' % (size/1e6)
            else:
                with open(tmp, 'wb') as fh:
                    fh.write(req.read())
                r = M.measure(tmp, e)
                if r.get('eligible'):
                    h = H.health(tmp, e['log_id'])
                    r.update({k: h[k] for k in h if k not in ('log_id', 'sigma')})
        except Exception as ex:
            r['note'] = 'error: %s' % ex
        if os.path.exists(tmp):
            os.remove(tmp)
        json.dump(r, open(dst, 'w'), indent=1)
        n_dl += 1
        n_ok += bool(r.get('eligible'))
        print('%3d %s %s' % (n_dl, e['log_id'], ('sigma %.3f H1 %s H2 %s' % (r['sigma'], r.get('h1'), r.get('h2')))
                             if r.get('eligible') else r.get('note', '')), flush=True)
        time.sleep(M.DELAY)
    print('downloads %d, eligible %d' % (n_dl, n_ok), flush=True)


if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2], sys.argv[3])
