"""Fetch MoTUS 2018 daily archives (Zenodo doi:10.5281/zenodo.1033386, CC BY 4.0) and keep
only one anemometer per day, converted by wpn_motus_convert.py (Stage P1, no evaluation).
Each archive (~110-140 MB) is downloaded to a temporary file, the member
<ddmmyy>anem<k>_20Hz.txt is extracted, converted to results/wpn_motus/motus_<day>_anem<k>.csv,
and the archive is deleted. Days whose CSV exists are skipped. Needs py7zr.
Usage: python3 motus_fetch.py <out dir> [anemometer number] [--days FILE] [--s8]
Day selection (S7_data_criteria.md T2): the days come from data/motus_days.csv through experiments/wd/day_guard.py, BEFORE any
network access. Without --days: every non-test day; with --days FILE (one day per line, yyyymmdd or yyyy-mm-dd): exactly those days;
a test day raises TestDayError unless --s8 is given, and with --s8 only test days are allowed. Days whose CSV exists are skipped.
"""
import argparse
import json
import os
import subprocess
import sys
import tempfile
import time
import urllib.request

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'wd'))
import day_guard  # noqa: E402

REC = 'https://zenodo.org/api/records/1033386'


def get(url, dst, tries=4):
    for k in range(tries):
        try:
            urllib.request.urlretrieve(url, dst)
            return
        except Exception as e:  # network retry with backoff
            print('retry', url, e, flush=True)
            time.sleep(2 ** (k + 1))
    raise RuntimeError('download failed: ' + url)


def plan(days, out, anem, keys):
    """[(iso day, record key)] still to fetch: days (yyyymmdd, already guard-checked) whose CSV is missing, in the record."""
    by_day = {day_guard.norm_day(k[:10]): k for k in keys}
    todo = []
    for d in days:
        iso = day_guard.iso_day(d)
        if os.path.exists(os.path.join(out, 'motus_%s_anem%d.csv' % (iso, anem))):
            continue
        if d not in by_day:
            print('%s: not in the Zenodo record' % iso, flush=True)
            continue
        todo.append((iso, by_day[d]))
    return todo


def main(out, anem, days_file=None, s8=False):
    days = day_guard.select_days('motus', days_file, s8)        # guard first: a refused day raises before the network
    open_todo = [d for d in days if not os.path.exists(os.path.join(out, 'motus_%s_anem%d.csv' % (day_guard.iso_day(d), anem)))]
    if not open_todo:
        print('motus: nothing to fetch (%d days all present)' % len(days), flush=True)
        return
    os.makedirs(out, exist_ok=True)
    import py7zr
    here = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'wpn')
    rec = json.load(urllib.request.urlopen(REC, timeout=60))
    links = {f['key']: f['links']['self'] for f in rec['files']}
    for day, key in plan(days, out, anem, sorted(links)):
        member = '%s%s%sanem%d_20Hz.txt' % (day[8:10], day[5:7], day[2:4], anem)
        dst = os.path.join(out, 'motus_%s_anem%d.csv' % (day, anem))
        with tempfile.TemporaryDirectory() as tmp:
            arc = os.path.join(tmp, 'a.7z')
            get(links[key], arc)
            with py7zr.SevenZipFile(arc) as z:
                names = [n for n in z.getnames() if n.endswith(member)]
                if not names:
                    print('%s: no %s (members: %s)' % (day, member, ','.join(z.getnames())), flush=True)
                    continue
                z.extract(path=tmp, targets=names)
            subprocess.run([sys.executable, os.path.join(here, 'wpn_motus_convert.py'),
                            os.path.join(tmp, names[0]), dst + '.part'], check=True)
            os.replace(dst + '.part', dst)                      # a crash never leaves a half file under the final name
        print('done', day, flush=True)


if __name__ == '__main__':
    ap = argparse.ArgumentParser()
    ap.add_argument('out')
    ap.add_argument('anem', nargs='?', type=int, default=7)
    ap.add_argument('--days', default=None)
    ap.add_argument('--s8', action='store_true')
    a = ap.parse_args()
    main(a.out, a.anem, a.days, a.s8)
