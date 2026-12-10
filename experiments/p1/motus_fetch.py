"""Fetch MoTUS 2018 daily archives (Zenodo doi:10.5281/zenodo.1033386, CC BY 4.0) and keep
only one anemometer per day, converted by wpn_motus_convert.py (Stage P1, no evaluation).
Each archive (~110-140 MB) is downloaded to a temporary file, the member
<ddmmyy>anem<k>_20Hz.txt is extracted, converted to results/wpn_motus/motus_<day>_anem<k>.csv,
and the archive is deleted. Days whose CSV exists are skipped. Needs py7zr.
Usage: python3 motus_fetch.py <out dir> [anemometer number]
"""
import json
import os
import subprocess
import sys
import tempfile
import time
import urllib.request

import py7zr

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


def main(out, anem):
    here = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'wpn')
    rec = json.load(urllib.request.urlopen(REC, timeout=60))
    files = sorted(rec['files'], key=lambda f: f['key'])
    for f in files:
        day = f['key'][:10]
        dst = os.path.join(out, 'motus_%s_anem%d.csv' % (day, anem))
        if os.path.exists(dst):
            continue
        member = '%s%s%sanem%d_20Hz.txt' % (day[8:10], day[5:7], day[2:4], anem)
        with tempfile.TemporaryDirectory() as tmp:
            arc = os.path.join(tmp, 'a.7z')
            get(f['links']['self'], arc)
            with py7zr.SevenZipFile(arc) as z:
                names = [n for n in z.getnames() if n.endswith(member)]
                if not names:
                    print('%s: no %s (members: %s)' % (day, member, ','.join(z.getnames())), flush=True)
                    continue
                z.extract(path=tmp, targets=names)
            subprocess.run([sys.executable, os.path.join(here, 'wpn_motus_convert.py'),
                            os.path.join(tmp, names[0]), dst], check=True)
        print('done', day, flush=True)


if __name__ == '__main__':
    main(sys.argv[1], int(sys.argv[2]) if len(sys.argv) > 2 else 7)
