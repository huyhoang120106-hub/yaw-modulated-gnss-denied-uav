"""Stage TI-2F (analysis/staged/env/TI2F_criteria.md): share of measured-wind segments whose horizontal
turbulence sigma_h = sqrt((var u + var v)/2) is below TI-2's validated range. Calibration/dev days only.
Usage (repo root): python3 -I experiments/p2/ti2f_real_sigma.py
"""
import csv
import glob
import os

import numpy as np

ROOT = os.getcwd()
S_VAL = 0.17       # [m/s] CHECK: lowest true sigma validated by TI-2 (Dryden 0.2 cells)
S_9PC = 0.30       # [m/s] CHECK: floor adds >= ~9 % below this
SHARE_MAX = 0.05   # [-] CHECK: NEGLIGIBLE if the share below S_VAL is under this in each source
FS = 20.0          # [Hz] MoTUS converted files
SEG = int(600*FS)  # 10-min segment (R3)
VALID_MIN = 0.9    # R3 / R7
REC = 15*60*20     # WFIP2 records per 15-min block
BAD = -9000.0      # EddyPro missing value
VAR_MIN = 1e-4     # R8


def split_days(path, key):
    with open(path) as f:
        r = list(csv.DictReader(f))
    return [d[key] for d in r if d['split'].startswith('calibration')]


def motus():
    out = []
    for day in split_days(os.path.join(ROOT, 'data', 'motus_days.csv'), 'day'):
        f = os.path.join(ROOT, 'results', 'wpn_motus', 'motus_%s_anem7.csv' % day)
        a = np.loadtxt(f, delimiter=',')
        n = a.shape[0]//SEG
        a = a[:n*SEG].reshape(n, SEG, 3)
        for s in a:
            if s[:, 2].mean() >= VALID_MIN:
                v = s[s[:, 2] > 0.5, :2]
                out.append(np.sqrt((v[:, 0].var() + v[:, 1].var())/2))
    return np.array(out)


def wfip2():
    out = []
    for day in split_days(os.path.join(ROOT, 'data', 'wfip2_days.csv'), 'day'):
        fs = [f for f in glob.glob(os.path.join(ROOT, 'results', 'wfip2_b0', 'met.z21.b0.%s.000000.son21m.full_output.csv' % day))
              if 'Copy' not in f]
        if not fs:
            raise SystemExit('missing WFIP2 b0 file for %s' % day)
        r = list(csv.reader(open(fs[0])))
        h, rec = r[1], r[3:]
        iw, iu, ivu, ivv = h.index('wind_speed'), h.index('used_records'), h.index('u_var'), h.index('v_var')
        for x in rec:
            ws, used, vu, vv = float(x[iw]), float(x[iu]), float(x[ivu]), float(x[ivv])
            if ws > BAD and ws < 99.99 and used >= VALID_MIN*REC and vu > BAD and vv > BAD and vu + vv >= VAR_MIN:
                out.append(np.sqrt((vu + vv)/2))
    return np.array(out)


def main():
    src = {'MoTUS': motus(), 'WFIP2': wfip2()}
    src['pooled'] = np.concatenate([src['MoTUS'], src['WFIP2']])
    print('TI-2F: measured horizontal turbulence sigma_h, calibration/dev days')
    print('%-7s %6s | %9s %9s | %6s %6s %6s [m/s]' % ('source', 'n', '<0.17', '<0.30', 'p1', 'p5', 'p50'))
    ok = True
    for k, s in src.items():
        b17, b30 = np.mean(s < S_VAL), np.mean(s < S_9PC)
        print('%-7s %6d | %8.2f%% %8.2f%% | %6.3f %6.3f %6.3f' % (k, s.size, 100*b17, 100*b30,
              np.percentile(s, 1), np.percentile(s, 5), np.percentile(s, 50)))
        if k != 'pooled':
            ok = ok and b17 < SHARE_MAX
    print('DECISION: %s' % ('NEGLIGIBLE' if ok else 'MATTERS'))


if __name__ == '__main__':
    main()
