"""SS stages D and T (analysis/staged/env/SS_criteria.md): RF's fetch, join and freeze with the table of steady cuts. The RF files are not changed.
  python3 -I ss_fetch.py --stage dev|test --part 3 --nparts 20 --out DIR
  python3 -I ss_fetch.py --stage dev|test --join rows*.csv --table OUT.csv
  python3 -I ss_fetch.py --freeze                  after the count of stage T, before any judged log reaches a filter"""
import argparse
import glob
import hashlib
import json
import os
import subprocess
import sys
import urllib.request

import pandas as pd

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rf_fetch as F  # noqa: E402

COUNT = {'dev': os.path.join(F.ENV, 'SS_count_dev.csv'), 'test': os.path.join(F.ENV, 'SS_count.csv')}
FREEZE = os.path.join(F.ENV, 'SS_freeze.json')
OWN = ['analysis/staged/env/SS_criteria.md', 'analysis/staged/env/SS_count.csv', 'experiments/rp/ss_count.py', 'experiments/rp/ss_fetch.py', 'experiments/ml/ss_eval.py']


def digest():
    return dict(F.digest(), **{f: hashlib.sha256(open(os.path.join(F.ROOT, f), 'rb').read()).hexdigest() for f in OWN})


def rf_unchanged():
    """The replay code, constants and filters are the ones frozen for RF stage B."""
    return json.load(open(os.path.join(F.ENV, 'RF_freeze.json'))) == F.digest()


def table(stage):
    c = pd.read_csv(COUNT[stage], dtype={'vehicle': str}); return c.sort_values(['log_id', 'cut']).drop_duplicates(['log_id', 'cut'])


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('--stage', choices=['dev', 'test']); ap.add_argument('--part', type=int); ap.add_argument('--nparts', type=int); ap.add_argument('--out'); ap.add_argument('--join', nargs='*'); ap.add_argument('--table'); ap.add_argument('--freeze', action='store_true')
    a = ap.parse_args()
    if not rf_unchanged():
        print('refused: the replay code or a filter is not the one frozen for RF'); return 1
    if a.freeze:
        json.dump(digest(), open(FREEZE, 'w'), indent=1); return 0
    if a.stage == 'test' and not (os.path.exists(FREEZE) and json.load(open(FREEZE)) == digest()):
        print('refused: stage T needs SS_freeze.json, and code and tables that still match it'); return 1
    t = table(a.stage)
    if a.table:
        r = pd.concat([pd.read_csv(f) for x in a.join for f in sorted(glob.glob(x))], ignore_index=True)
        t = t.assign(k=t.groupby('log_id').cumcount() + 1)
        m = t.merge(r.rename(columns={'cut': 'k'}), on=['log_id', 'k'], how='outer', indicator=True)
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
        subprocess.run([sys.executable, '-I', os.path.join(F.ROOT, 'experiments', 'rp', 'rf_convert.py'), f, os.path.join(a.out, i + '.mat'), '--cuts', *map(str, t[t.log_id == i].cut)], check=True)
        os.remove(f)
    print(len(ids), 'logs converted')
    return 0


if __name__ == '__main__':
    sys.exit(main())
