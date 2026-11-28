"""Stage WD: segment cutting, quality filter and labels on synthetic wind (python3 tests/test_wd_segments.py)."""
import os
import sys
import tempfile
import numpy as np
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'experiments', 'wd'))
import wd_segments as W

n = int(W.SEG_S*W.FS)
a = np.zeros((3*n + 100, 4))
a[:, 0] = 4.0                     # toward north 4 m/s
a[:, 1] = 3.0                     # toward east 3 m/s
a[:, 2] = np.where(np.arange(a.shape[0]) % 2 == 0, 0.5, -0.5)   # down, sigma 0.5 m/s
a[:, 3] = 1
rows, segs = W.cut(a, 'synt', '20160101', -120.0, 10.0, 'calibration/dev')
st = [r['start_sample'] for r in rows]
assert len(rows) == 3 and segs.shape == (3, 3, n), 'three whole segments (north, east, down)'
assert all(st[i + 1] - st[i] >= n for i in range(2)) and st[0] >= 0 and st[-1] + n <= a.shape[0], 'no overlap, inside'
assert st == W.starts(a.shape[0], 'synt', '20160101')[0], 'reproducible from the recorded seed'
assert st != W.starts(a.shape[0], 'synt', '20160102')[0], 'another day, other starts'
b = a.copy()                      # quality filter on the drawn segments
b[st[1] + 5:st[1] + 5 + 30, 3] = 0    # segment 1: a 1.5 s gap -> fails
b[st[2]:st[2] + 10, 3] = 0            # segment 2: a 0.5 s gap, 99.97 % valid -> passes
rows, segs = W.cut(b, 'synt', '20160101', -120.0, 10.0, 'calibration/dev')
assert abs(rows[0]['sigma_w'] - 0.5) < 1e-12 and segs[0, 2, 0] == 50, 'vertical component kept'
assert rows[0]['ok'] == 1 and rows[1]['ok'] == 0 and rows[2]['ok'] == 1, 'quality filter'
assert abs(rows[0]['u_mean_sensor'] - 5.0) < 1e-9 and abs(rows[0]['dir_toward_deg'] - np.degrees(np.arctan2(3, 4))) < 1e-9
assert abs(rows[0]['u_mean_20m'] - 5.0*2**W.ALPHA) < 1e-9 and rows[0]['sigma_u'] < 1e-12
assert rows[0]['class'] == 'light'
assert segs[0, 0, 0] == 400 and segs[0, 1, 0] == 300, 'int16 cm/s, rows north then east'
mid = (rows[0]['start_utc_s'] + W.SEG_S/2)/3600.0
assert rows[0]['daylight'] == int(6 <= (mid - 8.0) % 24 < 18), 'day / night from the local solar time at -120 deg'
# WFIP2 reader: instrument convention (+u from the east, +v from the north, +w up) -> (toward N, toward E, down)
with tempfile.TemporaryDirectory() as d:
    p = os.path.join(d, 'met.z21.00.20160301.000000.son21m.dat')
    open(p, 'w').write('2016,03,01,00,00,00,00,10,1.0,2.0,0.5,10.0\n2016,03,01,00,00,00,50,12,99.99,2.0,0.5,10.0\n')
    rec, x, ok = W.wfip2_read(p)
    assert list(rec) == [10, 12] and np.allclose(x[0], [-2.0, -1.0, -0.5]) and ok.tolist() == [True, False]
    day = W.wfip2_day([p])
    assert day.shape == (3, 4) and day[1, 3] == 0 and day[2, 3] == 0, 'record gap and bad code -> invalid'
print('test_wd_segments PASS')
