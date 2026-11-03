"""Stage B3e: fetch the R9 WFIP2 calibration days (wfip2_fetch.py plan) as 3D 20 Hz series.
Usage: python3 wfip2_fetch3.py <raw dir> <out dir> <data/wfip2_days.csv> [<extra days json>]
The extra json (data/wfip2_3d_extra_days.json, B3e) adds calibration/dev days: the 10 non-strong-class
days with the most strong 15-min records and 6 light days at evenly spaced median ranks.
Credentials from WDH_USER / WDH_PASS. Raw files are deleted after conversion. Resumable.
"""
import base64
import glob
import os
import subprocess
import sys

from wfip2_fetch import plan, DATASET, SONIC


def main(raw, out, days_csv, extra=None):
    from doe_dap_dl import DAP
    here = os.path.dirname(os.path.abspath(__file__))
    a = DAP('wdh.energy.gov', confirm_downloads=False)
    tok = base64.b64encode(('%s:%s' % (os.environ['WDH_USER'], os.environ['WDH_PASS'])).encode()).decode()
    a._auth = {'Authorization': 'Basic ' + tok}
    os.makedirs(raw, exist_ok=True)
    os.makedirs(out, exist_ok=True)
    days = plan(days_csv)
    if extra:
        import json
        e = json.load(open(extra))
        days += [d for d in e['extra_strong'] + e['light'] if d not in days]
    for d in days:
        dst = os.path.join(out, 'wfip2_%s_%s_3d.csv' % (d, SONIC))
        if os.path.exists(dst):
            continue
        f = {'Dataset': DATASET, 'date_time': {'between': [d + '000000', d + '235959']},
             'file_type': 'dat', 'ext1': SONIC}
        a.download_search(f, path=raw)
        subprocess.run([sys.executable, os.path.join(here, 'wfip2_convert3.py'), 'day', raw, d, SONIC, dst], check=True)
        for x in glob.glob(os.path.join(raw, '**', 'met.z21.00.%s.*.%s.dat' % (d, SONIC)), recursive=True):
            os.remove(x)
        print('done', d, flush=True)


if __name__ == '__main__':
    main(*sys.argv[1:5])
