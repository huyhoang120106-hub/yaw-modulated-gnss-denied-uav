"""Fetch WFIP2 raw 20 Hz sonic days (wfip2/met.z21.00, son21m) from the Wind Data Hub and convert
them with wfip2_convert.py (rule R9, analysis/staged/P1_rules.md). Needs `pip install doe-dap-dl numpy`
and a free Wind Data Hub account: credentials from the environment variables WDH_USER and WDH_PASS,
else the client prompts for them. Raw .dat files are deleted after conversion.
Usage:
  python3 wfip2_fetch.py plan <data/wfip2_days.csv>          print the R9 day selection
  python3 wfip2_fetch.py get <raw dir> <out dir> <yyyymmdd> [...]
  python3 wfip2_fetch.py get <raw dir> <out dir> plan <data/wfip2_days.csv>
"""
import base64
import csv
import glob
import os
import subprocess
import sys

N_MOD = 10            # R9: calibration moderate days, spread over the medians
FORMAT_DAY = '20160223'
DATASET, SONIC = 'wfip2/met.z21.00', 'son21m'


def plan(days_csv):
    r = list(csv.DictReader(open(days_csv)))
    cal = [x for x in r if x['split'] == 'calibration/dev']
    mod = sorted([x for x in cal if x['class'] == 'moderate'], key=lambda x: (float(x['median_15min_mean']), x['day']))
    strong = [x['day'] for x in cal if x['class'] == 'strong']
    idx = sorted({round(i*(len(mod) - 1)/(N_MOD - 1)) for i in range(N_MOD)})
    sel = [FORMAT_DAY] + [mod[i]['day'] for i in idx] + strong
    return list(dict.fromkeys(sel))


def get(raw, out, days):
    from doe_dap_dl import DAP
    here = os.path.dirname(os.path.abspath(__file__))
    a = DAP('wdh.energy.gov', confirm_downloads=False)
    if os.environ.get('WDH_USER') and os.environ.get('WDH_PASS'):
        tok = base64.b64encode(('%s:%s' % (os.environ['WDH_USER'], os.environ['WDH_PASS'])).encode()).decode()
        a._auth = {'Authorization': 'Basic ' + tok}
    else:
        a.setup_basic_auth()
    os.makedirs(raw, exist_ok=True)
    os.makedirs(out, exist_ok=True)
    for d in days:
        dst = os.path.join(out, 'wfip2_%s_%s.csv' % (d, SONIC))
        if os.path.exists(dst):
            continue
        f = {'Dataset': DATASET, 'date_time': {'between': [d + '000000', d + '235959']},
             'file_type': 'dat', 'ext1': SONIC}
        a.download_search(f, path=raw)
        subprocess.run([sys.executable, os.path.join(here, 'wfip2_convert.py'), 'day', raw, d, SONIC, dst], check=True)
        for x in glob.glob(os.path.join(raw, '**', 'met.z21.00.%s.*.%s.dat' % (d, SONIC)), recursive=True):
            os.remove(x)


if __name__ == '__main__':
    if sys.argv[1] == 'plan':
        print(' '.join(plan(sys.argv[2])))
    else:
        days = plan(sys.argv[5]) if sys.argv[4] == 'plan' else sys.argv[4:]
        get(sys.argv[2], sys.argv[3], days)
