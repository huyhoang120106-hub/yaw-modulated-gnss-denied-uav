"""Line graph for talks: how far a drone flies without GPS until its position error exceeds 10 m and 25 m, S8 test flights.   python3 figures/fig_error_curve.py <out.png>
Reads analysis/staged/env/S8_error_curve.csv (figures/fig_error_curve_data.py). Vietnamese labels, decimal comma not needed (whole metres)."""
import os
import sys

import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt  # noqa: E402
import numpy as np  # noqa: E402
import pandas as pd  # noqa: E402

INK, INK2, GRID = '#191919', '#666666', '#e6e6e6'
NAMES = {'e2cm5': ('E2 (của em)', '#257de0'), 'crc5x_pool': ('Crocoll*', '#f47230'), 'e0p_def_cm': ('PX4*', '#00b894'), 'vb5': ('VB', '#f2a600'), 'iaer1005': ('IAE', '#ee7fac')}
d = pd.read_csv(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'analysis', 'staged', 'env', 'S8_error_curve.csv'), index_col=0)
plt.rcParams.update({'font.family': ['Inter', 'DejaVu Sans'], 'font.size': 14, 'text.color': INK})
fig = plt.figure(figsize=(12.8, 7.2), facecolor='white')
ax = fig.add_axes((0.075, 0.13, 0.61, 0.66))
for y, t in ((10, 'Mức ±10 m'), (25, 'Mức ±25 m')):
    ax.axhline(y, color=INK2, lw=1.5, ls=(0, (6, 4)), zorder=1)
    ax.text(3, y + 0.35, t, color=INK2, fontsize=13, va='bottom')
for f, (n, c) in reversed(NAMES.items()):
    ax.plot(d[f], d.index, color=c, lw=3.5 if f == 'e2cm5' else 2.2, solid_capstyle='round', solid_joinstyle='round', zorder=4 if f == 'e2cm5' else 3)
    ax.scatter(d.loc[[10, 25], f], [10, 25], s=90 if f == 'e2cm5' else 60, color=c, edgecolor='white', linewidth=2, zorder=6 if f == 'e2cm5' else 5)
for y in (10, 25):
    x = d.loc[y, 'e2cm5']
    ax.annotate(f'{x:.0f} m', (x, y), xytext=(10, -21), textcoords='offset points', fontsize=16, fontweight='bold', color=INK)
ax.set(xlim=(0, 350), ylim=(0, 28), xticks=range(0, 351, 50), yticks=range(0, 26, 5))
ax.set_xlabel('Quãng bay sau khi mất GPS (m)', color=INK2, labelpad=8)
ax.set_ylabel('Sai số vị trí (m)', color=INK2, labelpad=8)
ax.grid(color=GRID, lw=1)
ax.set_axisbelow(True)
ax.tick_params(length=0, colors=INK2)
for k, s in ax.spines.items():
    s.set_visible(k == 'bottom')
    s.set_color('#bdbdbd')
fig.text(0.03, 0.925, 'Mất GPS, sai số của E2 lớn chậm nhất', fontsize=25, fontweight='bold')
fig.text(0.03, 0.865, 'Mỗi điểm: quãng bay mà tới đó một nửa số chuyến đã lệch quá mức sai số bên trái', fontsize=15, color=INK2)
x0, xa, xb, y0 = 0.735, 0.900, 0.972, 0.700                       # legend and table in one
fig.text(x0, y0 + 0.055, 'Bay được trước khi lệch quá', fontsize=13, color=INK2)
fig.text(xa, y0, '10 m', fontsize=13, color=INK2, ha='right')
fig.text(xb, y0, '25 m', fontsize=13, color=INK2, ha='right')
for i, (f, (n, c)) in enumerate(NAMES.items()):
    y, b = y0 - 0.062*(i + 1), 'bold' if f == 'e2cm5' else 'normal'
    fig.add_artist(plt.Line2D([x0, x0 + 0.018], [y + 0.009]*2, color=c, lw=4, solid_capstyle='round'))
    fig.text(x0 + 0.026, y, n, fontsize=13, fontweight=b)
    fig.text(xa, y, f'{d.loc[10, f]:.0f} m', fontsize=14, fontweight=b, ha='right')
    fig.text(xb, y, f'{d.loc[25, f]:.0f} m', fontsize=14, fontweight=b, ha='right')
fig.text(x0, 0.135, '* Bản mạnh nhất của mỗi loại\n600 đoạn gió đo thật (S8)\nDrone mô phỏng 3D\nChưa áp dụng luật dừng', fontsize=12, color=INK2, linespacing=1.5)
fig.savefig(sys.argv[1], dpi=200, facecolor='white')
