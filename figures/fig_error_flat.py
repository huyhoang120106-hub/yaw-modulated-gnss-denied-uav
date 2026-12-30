"""Two flatter versions of figures/fig_error_curve.py for talks (same data, analysis/staged/env/S8_error_curve.csv).   python3 figures/fig_error_flat.py <tracks.png> <lines.png>
tracks: one horizontal line per algorithm, its length = the distance flown until half of the flights exceed 10 m and 25 m. lines: tolerance across, distance up (higher = better)."""
import os
import sys

import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt  # noqa: E402
import pandas as pd  # noqa: E402

INK, INK2, GRID = '#191919', '#666666', '#e6e6e6'
NAMES = {'e2cm5': ('E2 (của em)', '#257de0'), 'crc5x_pool': ('Crocoll*', '#f47230'), 'e0p_def_cm': ('PX4*', '#00b894'), 'vb5': ('VB', '#f2a600'), 'iaer1005': ('IAE', '#ee7fac')}
NOTE = '* Bản mạnh nhất của mỗi loại.  600 đoạn gió đo thật (S8), drone mô phỏng 3D, chưa áp dụng luật dừng.'
d = pd.read_csv(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'analysis', 'staged', 'env', 'S8_error_curve.csv'), index_col=0)
plt.rcParams.update({'font.family': ['Inter', 'DejaVu Sans'], 'font.size': 14, 'text.color': INK})


def frame(title, sub, box):
    fig = plt.figure(figsize=(12.8, 7.2), facecolor='white')
    fig.text(0.03, 0.925, title, fontsize=25, fontweight='bold')
    fig.text(0.03, 0.865, sub, fontsize=15, color=INK2)
    fig.text(0.03, 0.025, NOTE, fontsize=12, color=INK2)
    ax = fig.add_axes(box)
    ax.set_axisbelow(True)
    ax.tick_params(length=0, colors=INK2)
    for s in ax.spines.values():
        s.set_visible(False)
    return fig, ax


# ---- one horizontal line per algorithm
fig, ax = frame('Mất GPS, E2 bay xa nhất trước khi lệch', 'Quãng bay mà tới đó một nửa số chuyến đã lệch quá 10 m và quá 25 m', (0.155, 0.17, 0.80, 0.60))
for i, (f, (n, c)) in enumerate(NAMES.items()):
    y, a, b, own = -i, d.loc[10, f], d.loc[25, f], f == 'e2cm5'
    ax.plot([0, b], [y, y], color=c, lw=7 if own else 5, solid_capstyle='round', zorder=3)
    ax.scatter([a, b], [y, y], s=260 if own else 190, color=['white', c], edgecolor=c, linewidth=3.5, zorder=4)
    for x in (a, b):
        ax.text(x, y + 0.24, f'{x:.0f} m', ha='center', fontsize=17 if own else 14, fontweight='bold' if own else 'normal')
    ax.text(-8, y, n, ha='right', va='center', fontsize=17 if own else 15, fontweight='bold' if own else 'normal')
for x, t in ((d.loc[10, 'e2cm5'], 'lệch quá 10 m'), (d.loc[25, 'e2cm5'], 'lệch quá 25 m')):
    ax.text(x, 0.56, t, ha='center', fontsize=13, color=INK2)
ax.set(xlim=(0, 335), ylim=(-4.5, 0.85), xticks=range(0, 301, 50), yticks=[])
ax.grid(axis='x', color=GRID, lw=1)
ax.set_xlabel('Quãng bay sau khi mất GPS (m)', color=INK2, labelpad=8)
fig.savefig(sys.argv[1], dpi=200, facecolor='white')

# ---- tolerance across, distance up
fig, ax = frame('Mất GPS, E2 bay xa nhất ở cả mức 10 m và 25 m', 'Đường càng cao càng tốt: quãng bay mà tới đó một nửa số chuyến đã lệch quá mức sai số', (0.085, 0.17, 0.68, 0.64))
g = d.loc[5:25]
for x in (10, 25):
    ax.axvline(x, color=INK2, lw=1.5, ls=(0, (6, 4)), zorder=1)
for f, (n, c) in reversed(NAMES.items()):
    own = f == 'e2cm5'
    ax.plot(g.index, g[f], color=c, lw=3.5 if own else 2.2, solid_capstyle='round', solid_joinstyle='round', zorder=4 if own else 3)
    ax.scatter([10, 25], g.loc[[10, 25], f], s=90 if own else 60, color=c, edgecolor='white', linewidth=2, zorder=6 if own else 5, clip_on=False)
ax.annotate(f'{g.loc[10, "e2cm5"]:.0f} m', (10, g.loc[10, 'e2cm5']), xytext=(-8, 12), textcoords='offset points', ha='right', fontsize=16, fontweight='bold')
for f, y in {'e2cm5': 312, 'crc5x_pool': 281, 'vb5': 190, 'e0p_def_cm': 168, 'iaer1005': 146}.items():      # NUMERIC: label heights, spread so that they do not overlap; a leader joins each to its line
    n, c = NAMES[f]
    ax.plot([25.3, 25.9], [g.loc[25, f], y], color='#bdbdbd', lw=1, clip_on=False, zorder=2)
    ax.plot([26.05, 26.5], [y, y], color=c, lw=4, solid_capstyle='round', clip_on=False)
    ax.text(26.85, y, f'{n}  {g.loc[25, f]:.0f} m', va='center', fontsize=15 if f == 'e2cm5' else 14, fontweight='bold' if f == 'e2cm5' else 'normal')
ax.set(xlim=(4.5, 25), ylim=(0, 330), xticks=range(5, 26, 5), yticks=range(0, 301, 50))
ax.set_xticklabels([f'{t} m' for t in range(5, 26, 5)])
for t in ax.get_xticklabels():
    if t.get_text() in ('10 m', '25 m'):
        t.set(fontweight='bold', color=INK)
ax.grid(axis='y', color=GRID, lw=1)
ax.set_xlabel('Sai số vị trí cho phép', color=INK2, labelpad=8)
ax.set_ylabel('Quãng bay sau khi mất GPS (m)', color=INK2, labelpad=8)
fig.savefig(sys.argv[2], dpi=200, facecolor='white')
