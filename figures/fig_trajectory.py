"""Trajectories for talks, one S8 segment.   python3 figures/fig_trajectory.py <dir of s8 .mat> <dir of crc5x_pool .mat> <s8_features.csv> <S8_error_40s.csv> <mission.png> <compare.png> [seed]
Segment 93251: over the 600 segments the one whose error at 40 s and L20 (the two quantities shown) of the five algorithms are closest to their medians (smallest sum of squared log ratios), not chosen by eye.
Top view: along = North from the final entry, drawn to the right; across = West, drawn upwards (North right, West up = a map turned by 90 degrees). Same scale on both axes.
The origin is the last 1 Hz sample at or before the final entry, as in experiments/p3d/p3n_export_eval.m (dentry); the stop and exit samples are checked against the exported ds20_12 and L20.
Lines are cubic splines through the 1 Hz samples (drawing only); every number is read at a sample."""
import sys

import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt  # noqa: E402
import numpy as np  # noqa: E402
import pandas as pd  # noqa: E402
import scipy.io as sio  # noqa: E402
from scipy.interpolate import CubicSpline  # noqa: E402

INK, INK2, RED, ON, OFF = '#191919', '#666666', '#c62f30', '#eef5fd', '#f4f4f4'
NAMES = {'e2cm5': ('E2 (của em)', '#257de0'), 'crc5x_pool': ('Crocoll*', '#f47230'), 'iaer1005': ('IAE', '#ee7fac'), 'vb5': ('VB', '#f2a600'), 'e0p_def_cm': ('PX4*', '#00b894')}
mats, crc, feat, tab40, out1, out2 = sys.argv[1:7]
SEED = int(sys.argv[7]) if len(sys.argv) > 7 else 93251
T_MARK = 40                                     # [s] NUMERIC: time after the loss at which the positions are compared (about 200 m at 5 m/s)
plt.rcParams.update({'font.family': ['Inter', 'DejaVu Sans'], 'font.size': 14, 'text.color': INK})


class Flight:
    def __init__(self, f):
        r = sio.loadmat(f'{crc if f == "crc5x_pool" else mats}/s8_{f}_{SEED}.mat', squeeze_me=True, struct_as_record=False)['r']
        self.ev, self.t = r.events, r.t - (r.events.t_entry - r.events.t_loss)      # t = 0 at the final entry, i.e. the loss that counts
        self.k0 = np.flatnonzero(self.t <= 1e-9)[-1]
        n0 = r.x_true[0, self.k0]
        self.p, self.h = np.array([r.x_true[0] - n0, -r.x_true[1]]), np.array([r.x_hat[0] - n0, -r.x_hat[1]])
        self.run, self.err = np.hypot(*(self.p - self.p[:, [self.k0]])), np.hypot(*(self.p - self.h))
        self.sp, self.sh = CubicSpline(self.t, self.p, axis=1), CubicSpline(self.t, self.h, axis=1)

    def at(self, dist):
        k = np.flatnonzero((self.t > 0) & (np.abs(self.run - dist) < 1e-3))
        assert len(k) == 1, (dist, k)
        return k[0]

    def line(self, a, b, est=False):
        return (self.sh if est else self.sp)(np.linspace(a, b, max(int(20*(b - a)), 2)))


def bare(ax):
    ax.set_aspect('equal')
    ax.tick_params(length=0, colors=INK2)
    for s in ax.spines.values():
        s.set_visible(False)


def head(title, sub, foot):
    fig = plt.figure(figsize=(12.8, 7.2), facecolor='white')
    fig.text(0.03, 0.925, title, fontsize=25, fontweight='bold')
    fig.text(0.03, 0.868, sub, fontsize=15, color=INK2)
    fig.text(0.03, 0.025, foot, fontsize=12, color=INK2)
    return fig


def key(fig, x, y, text, **kw):
    fig.add_artist(plt.Line2D([x, x + 0.03], [y + 0.008]*2, **kw))
    fig.text(x + 0.038, y, text, fontsize=13)


W, H, DASH = 12.8, 7.2, dict(color=INK2, lw=1.6, ls=(0, (5, 3)))
# ---- 1. the mission of E2: learning with GPS, then the leg without it
e = Flight('e2cm5')
g = pd.read_csv(feat, usecols=['seed', 'flyer', 'L20', 'ds20_12', 'dg20_12']).query('seed == @SEED and flyer == "e2cm5"').iloc[0]
assert g.dg20_12 == 0 and e.ev.n_loops == 4
i1, i2, c = e.at(g.ds20_12), e.at(g.L20), '#257de0'
a8, b8 = e.ev.t_f8 - e.ev.t_entry, e.ev.t_runup - e.ev.t_entry
fig = head('Drone học gió khi còn GPS, rồi tự dừng khi mất GPS', 'Đường bay của E2 trong một chuyến, nhìn từ trên xuống',
           f'Mô phỏng 3D trong gió đo thật (S8, đoạn {SEED}, chuyến gần mức điển hình nhất). Lược bớt các đoạn bay thẳng khi còn GPS. Mức sai số cho phép: 10 m.')
w1, w2, gap, h, sc, yb = 130., 235., 10., 108., 11.9/375, 0.265    # [m] x 4, [in/m], figure fraction: the same scale in both parts
f8 = e.line(a8, b8)
mid = (f8.max(axis=1) + f8.min(axis=1))/2
a1 = fig.add_axes((0.035, yb, w1*sc/W, h*sc/H), facecolor=ON)
a2 = fig.add_axes((0.035 + (w1 + gap)*sc/W, yb, w2*sc/W, h*sc/H))
for a in (a1, a2):
    bare(a)
a1.set(xlim=(mid[0] - w1/2, mid[0] + w1/2), ylim=(mid[1] - 52, mid[1] + 56), xticks=[], yticks=[])
a2.set(xlim=(-50, 185), ylim=(-52, 56), xticks=(0, 50, 100, 150), yticks=[])
a2.axvspan(-50, 0, color=ON, lw=0)
a2.axvspan(0, 185, color=OFF, lw=0)
a2.axvline(0, color=INK2, lw=1.5)
a1.plot(*f8, color=c, lw=2)
a1.text(mid[0], mid[1] + 48, 'Còn GPS', ha='center', va='center', fontsize=16, fontweight='bold')
a1.text(mid[0], mid[1] - 44, 'Bay 4 vòng số 8: đo gió, hiệu chỉnh lực cản', ha='center', va='center', fontsize=12.5, color=INK2)
te = 0.5*(e.t[i2] + e.t[i2 + 5])
a2.plot(*e.line(0, te, est=True), zorder=4, **DASH)
a2.plot(*e.line(-9.9, e.t[i1]), color=c, lw=3.5, zorder=3)
a2.plot(*e.line(e.t[i1], te), color=c, lw=2.5, alpha=0.4, zorder=3)
a2.text(-25, 48, 'Còn GPS', ha='center', va='center', fontsize=16, fontweight='bold')
a2.text(92, 48, 'Mất GPS', ha='center', va='center', fontsize=16, fontweight='bold')
a2.scatter(*e.p[:, i1], s=190, color=c, edgecolor='white', linewidth=2.5, zorder=6)
a2.annotate(f'E2 tự dừng ở {e.run[i1]:.0f} m\n(mới lệch {e.err[i1]:.0f} m)', e.p[:, i1], xytext=(e.p[0, i1], 25), ha='center', va='center', fontsize=15, fontweight='bold', arrowprops=dict(arrowstyle='-', color='#a8a8a8', shrinkB=9))
a2.plot(*np.array([e.p[:, i2], e.h[:, i2]]).T, color=RED, lw=2.5, zorder=5)
a2.scatter(*e.p[:, i2], s=80, color=RED, edgecolor='white', linewidth=2, zorder=6)
a2.annotate(f'Nếu cứ bay tiếp, tới {e.run[i2]:.0f} m\nthì lệch quá 10 m', e.p[:, i2], xytext=(136, -34), ha='center', va='center', fontsize=13.5, arrowprops=dict(arrowstyle='-', color='#a8a8a8', shrinkB=7))
a2.set_xlabel('Quãng bay sau khi mất GPS (m)', color=INK2, labelpad=6)
a2.xaxis.set_label_coords(0.62, -0.115)
key(fig, 0.035, 0.12, 'Đường bay thật', color=c, lw=3.5)
key(fig, 0.200, 0.12, 'Nơi drone tưởng mình đang ở', **DASH)
key(fig, 0.450, 0.12, 'Độ lệch', color=RED, lw=2.5)
fig.savefig(out1, dpi=200, facecolor='white')
print('mission: stop %.1f m error %.2f, exit %.1f m error %.2f' % (e.run[i1], e.err[i1], e.run[i2], e.err[i2]))

# ---- 2. five algorithms in the same wind, one panel each
fig = head('Cùng một cơn gió, E2 lệch ít nhất', f'Đường bay trong {T_MARK} giây đầu sau khi mất GPS, nhìn từ trên xuống, cùng tỉ lệ',
           f'* Bản mạnh nhất của mỗi loại. Mô phỏng 3D trong gió đo thật (S8, đoạn {SEED}, chuyến gần mức điển hình nhất). Thường lệch = số giữa (trung vị).')
F = {f: Flight(f) for f in NAMES}
j = {f: np.argmin(np.abs(v.t - T_MARK)) for f, v in F.items()}
order = sorted(F, key=lambda f: F[f].err[j[f]])
assert order[0] == 'e2cm5'
m40 = pd.read_csv(tab40, index_col='seed')
assert all(abs(m40.loc[SEED, f] - F[f].err[j[f]]) < 0.01 for f in F)
pts = np.hstack([np.hstack([v.line(0, v.t[j[f]]), v.line(0, v.t[j[f]], est=True)]) for f, v in F.items()])
x1, y0, y1, w = max(228., pts[0].max() + 8), pts[1].min() - 9, pts[1].max() + 9, 0.300
hh = w*W*(y1 - y0)/x1/H
top = (0.755, 0.755 - hh - 0.165)
for i, f in enumerate(order):
    v, k, (n, c) = F[f], j[f], NAMES[f]
    left = 0.03 + 0.32*(i % 3)
    ax = fig.add_axes((left, top[i//3] - hh, w, hh), facecolor=OFF)
    bare(ax)
    ax.set(xlim=(0, x1), ylim=(y0, y1), yticks=[], xticks=(0, 100, 200))
    ax.set_xticklabels(['0', '100 m', '200 m'], fontsize=11.5)
    ax.plot(*v.line(0, v.t[k], est=True), zorder=4, **DASH)
    ax.plot(*v.line(0, v.t[k]), color=c, lw=3.2, zorder=3)
    ax.plot(*np.array([v.p[:, k], v.h[:, k]]).T, color=RED, lw=2.5, zorder=5)
    ax.scatter(*v.p[:, k], s=80, color=c, edgecolor='white', linewidth=2, zorder=6)
    fig.text(left, top[i//3] + 0.014, n, fontsize=16, fontweight='bold')
    fig.text(left + w, top[i//3] + 0.014, f'lệch {v.err[k]:.0f} m', fontsize=16, fontweight='bold', color=RED, ha='right')
    ax.text(0.03, 0.06, f'600 chuyến: thường lệch {m40[f].median():.0f} m', transform=ax.transAxes, fontsize=12, color=INK2)
    print(f, 't %.2f run %.1f error %.2f median %.1f' % (v.t[k], v.run[k], v.err[k], m40[f].median()))
yk = top[1] - 0.06
key(fig, 0.695, yk, 'Đường bay thật', color=INK, lw=3.2)
key(fig, 0.695, yk - 0.055, 'Nơi drone tưởng mình đang ở', **DASH)
key(fig, 0.695, yk - 0.110, f'Độ lệch sau {T_MARK} giây', color=RED, lw=2.5)
fig.savefig(out2, dpi=200, facecolor='white')
