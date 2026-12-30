"""RF stages A and B: the logs of one job, downloaded, converted (rf_convert.py) and deleted; and the join of the replay's rows with the counted table.
  python3 -I rf_fetch.py --half dev --part 3 --nparts 20 --out DIR        logs 3, 23, 43, ... of the half (RF_count.csv order)
  python3 -I rf_fetch.py --join rows*.csv --half dev --table OUT.csv      the table rf_eval.py reads
Test logs are refused unless the freeze file of stage A is there and still matches the code."""
import argparse
import glob
import hashlib
import json
import os
import subprocess
import sys
import urllib.request

import pandas as pd

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
ENV = os.path.join(ROOT, 'analysis', 'staged', 'env')
CODE = ['config/rf_params.m', 'experiments/ml/rf_eval.py', 'experiments/rp/rf_build.m', 'experiments/rp/rf_convert.py', 'experiments/rp/rf_count.py', 'experiments/rp/rf_fetch.py', 'experiments/rp/rf_fly.m', 'experiments/rp/rf_load.m',
        'experiments/rp/rf_make.m', 'experiments/rp/rf_replay.m', 'experiments/rp/rf_run.m', 'experiments/rp/rf_score.m', 'experiments/rp/rf_step.m', 'experiments/rp/rf_akf_step.m', 'experiments/rp/rf_vehicle.m', 'experiments/ml/rf_scale.py',
        'config/p3n_flyers.m', 'config/p3n_params.m', 'config/p3n_wlaw.m', 'analysis/staged/env/RF_count.csv', 'analysis/staged/env/RF_criteria.md', 'analysis/staged/env/RF_scales.json']


def digest():
    fs = CODE + sorted(os.path.relpath(f, ROOT).replace(os.sep, '/') for f in glob.glob(os.path.join(ROOT, 'estimator', '*.m')))      # the filters themselves too
    return {f: hashlib.sha256(open(os.path.join(ROOT, f), 'rb').read()).hexdigest() for f in fs}


def table(half, first=0, count=os.path.join(ENV, 'RF_count.csv')):
    """The counted outages of a half; first = N: only the earliest outage of the first log of the first N vehicles (Section 10, choice of the start setting)."""
    c = pd.read_csv(count); c = c[(c.half == half) & c.cut.notna()].drop_duplicates(['log_id', 'cut'])
    keep = c.sort_values('log_id').drop_duplicates(['vehicle', 'dur'])[['log_id']]                      # double uploads (as rf_count.verdict)
    c = c[c.log_id.isin(keep.log_id)].sort_values(['log_id', 'cut'])
    return c.drop_duplicates('vehicle').sort_values('vehicle').head(first).sort_values(['log_id', 'cut']) if first else c


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('--half', choices=['dev', 'test']); ap.add_argument('--first', type=int, default=0); ap.add_argument('--part', type=int); ap.add_argument('--nparts', type=int); ap.add_argument('--out'); ap.add_argument('--join', nargs='*'); ap.add_argument('--table'); ap.add_argument('--freeze', action='store_true')
    a = ap.parse_args(); fz = os.path.join(ENV, 'RF_freeze.json')
    if a.freeze:
        json.dump(digest(), open(fz, 'w'), indent=1); return 0
    if a.half == 'test' and not (os.path.exists(fz) and json.load(open(fz)) == digest()):
        print('refused: the test half needs RF_freeze.json of stage A, and code that still matches it'); return 1
    t = table(a.half, a.first)
    if a.table:
        r = pd.concat([pd.read_csv(f) for x in a.join for f in sorted(glob.glob(x))], ignore_index=True)
        t = t.assign(k=t.groupby('log_id').cumcount() + 1)[['log_id', 'k', 'half', 'vehicle', 'hw', 'cut', 't_pre', 't_move', 'v_std']].merge(r[['set']].drop_duplicates(), how='cross')
        m = t.merge(r.rename(columns={'cut': 'k'}), on=['log_id', 'k', 'set'], how='outer', indicator=True)
        print(f'{len(t)} outages counted, {len(m)} rows; without a row {int((m._merge == "left_only").sum())}, not counted {int((m._merge == "right_only").sum())}')
        m.drop(columns=['_merge', 'k']).to_csv(a.table, index=False)
        return 0 if (m._merge == 'both').all() else 1
    ids = sorted(t.log_id.unique())[a.part - 1::a.nparts]; os.makedirs(a.out, exist_ok=True)
    for i in ids:
        f = os.path.join(a.out, i + '.ulg')
        for k in range(4):
            try:
                urllib.request.urlretrieve(f'https://cdn.logs.px4.io/{i}.ulg', f); break
            except OSError as e:
                if k == 3:
                    raise
                print('again:', type(e).__name__)
        subprocess.run([sys.executable, '-I', os.path.join(ROOT, 'experiments', 'rp', 'rf_convert.py'), f, os.path.join(a.out, i + '.mat'), '--cuts', *map(str, t[t.log_id == i].cut)], check=True)
        os.remove(f)
    print(len(ids), 'logs converted')
    return 0


if __name__ == '__main__':
    sys.exit(main())
