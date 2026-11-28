"""Stage WD: segment cutting, quality filter and labels on synthetic wind (python3 tests/test_wd_segments.py)."""
import os
import sys
import numpy as np
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'experiments', 'wd'))
import wd_segments as W

n = int(W.SEG_S*W.FS)
a = np.zeros((3*n + 100, 3))
a[:, 0] = 4.0                     # toward north 4 m/s
a[:, 1] = 3.0                     # toward east 3 m/s
a[:, 2] = 1
a[n + 5:n + 5 + 30, 2] = 0        # segment 1: a 1.5 s gap -> fails
a[2*n:2*n + 10, 2] = 0            # segment 2: a 0.5 s gap, 99.97 % valid -> passes
rows, segs = W.cut(a, 'synt', '20160101', -120.0, 10.0, 'calibration/dev')
assert len(rows) == 3 and segs.shape == (3, 2, n), 'three whole segments, the tail dropped'
assert rows[0]['ok'] == 1 and rows[1]['ok'] == 0 and rows[2]['ok'] == 1, 'quality filter'
assert abs(rows[0]['u_mean_sensor'] - 5.0) < 1e-9 and abs(rows[0]['dir_toward_deg'] - np.degrees(np.arctan2(3, 4))) < 1e-9
assert abs(rows[0]['u_mean_20m'] - 5.0*2**W.ALPHA) < 1e-9 and rows[0]['sigma_u'] < 1e-12
assert rows[0]['class'] == 'light'
assert segs[0, 0, 0] == 400 and segs[0, 1, 0] == 300, 'int16 cm/s, rows north then east'
assert rows[0]['daylight'] == 1, 'segment mid 00:13 UTC at -120 deg: local solar 16.2 h -> day'
r2, _ = W.cut(a, 'synt', '20160101', 60.0, 10.0, '')
assert r2[0]['daylight'] == 0, 'at +60 deg: local solar 4.2 h -> night'
print('test_wd_segments PASS')
