"""Stage V1 (analysis/staged/env/V1_criteria.md): library of real coloured vibration for the simulator, from the
RV2 healthy vehicles. Usage: python3 -I rv2_library.py <RV2 out dir (logs/ and JSON)> <out csv> [3]
Per measured vehicle: its steady in-air runs (as RV2), high-passed as RV2 (centred 1 s moving average removed),
concatenated up to T_LIB s, per sample (the log's own rate; one sample per filter step when replayed).
CSV columns: vehicle (1..n), ax, ay [m/s^2]; a header line per vehicle comment in the README.
With the third argument 3 (stage S5, the 3D port; decision 2026-12-04 "trích lại từ log thật"): the same runs and
samples with az added (data/vib_real3.csv); its ax, ay columns equal data/vib_real.csv's."""
import glob
import json
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rv2_white as rv2   # noqa: E402

T_LIB = 120.0                  # CHECK: [s] per vehicle in the library


def main(d, out, n_ax='2'):
    n_ax = int(n_ax)
    assert n_ax in (2, 3), 'n_ax must be 2 or 3'
    rows = []
    meta = []
    js = sorted(glob.glob(os.path.join(d, '*.json')))
    for iv, f in enumerate(js, start=1):
        j = json.load(open(f))
        runs, rate = rv2.series(os.path.join(d, 'logs', j['log_id'] + '.ulg'), n_ax)
        n_hp = int(round(rv2.HP_S*rate)) | 1
        ker = np.ones(n_hp)/n_hp
        H = []
        for r in sorted(runs, key=lambda r: -r[0].size):
            hh = []
            for a in r:
                a = a.astype(float)
                ma = np.convolve(a, ker, mode='valid')
                hh.append(a[n_hp//2:n_hp//2 + ma.size] - ma)
            H.append(np.vstack(hh))
        h = np.hstack(H)[:, :int(T_LIB*rate)]
        w = np.mean(np.diff(h, axis=1)**2, axis=1)/2
        meta.append((iv, j['log_id'], rate, h.shape[1], float(np.sqrt(np.mean(w[:2]))), j['axes'][0]['q'], j['axes'][1]['q'],
                     float(np.sqrt(w[2])) if n_ax == 3 else float('nan')))
        fmt = '%d' + ',%.4f'*n_ax
        for k in range(h.shape[1]):
            rows.append(fmt % ((iv,) + tuple(h[:, k])))
    with open(out, 'w') as fo:
        fo.write('vehicle,' + ','.join(['ax', 'ay', 'az'][:n_ax]) + '\n')
        fo.write('\n'.join(rows) + '\n')
    for m in meta:
        print('vehicle %d log %s rate %.0f Hz samples %d sigma(diff) %.3f q_x %.2f q_y %.2f sigma_z(diff) %.3f' % m)


if __name__ == '__main__':
    main(*sys.argv[1:])
