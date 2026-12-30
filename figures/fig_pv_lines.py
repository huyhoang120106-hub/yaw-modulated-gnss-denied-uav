"""Figure (lines), stage PV: true position error against the distance flown from the final entry, per dev segment,
the honest flyer (e2c + KM) against E0 (PX4-style), IAE-R and VB(s). Where a line first crosses 100 m (half of a
W = 200 m corridor) is L*_200 (analysis/staged/env/PV_criteria.md). Source: results/env/pv_lines.csv, written by
experiments/p2/pv_lines.m from the PV flights. Run from the repository root: python3 figures/fig_pv_lines.py
"""
import csv
from collections import defaultdict
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

SRC = "results/env/pv_lines.csv"
OUT = "figures/fig_pv_lines.png"
SEG = ["92754", "92757", "92790", "92769", "92758", "92761", "92768", "92777"]
FLY = [("e2c", "Của mình (E2, trung thực)", "#257de0"), ("e0p", "E0 kiểu PX4", "#f47230"),
       ("iaer", "IAE-R", "#00b894"), ("vbt", "VB(s)", "#f2a600")]
HALF = 100.0       # W = 200 m corridor: out when the error exceeds W/2
YMAX, XMAX = 160.0, 1600.0
ink, muted, grid = "#1f1f1e", "#6b6a64", "#e4e2dc"

c = defaultdict(list)
for x in csv.DictReader(open(SRC, encoding="utf-8")):
    c[(x["seed"], x["flyer"])].append((float(x["d"]), float(x["err"])))

fig, axes = plt.subplots(2, 4, figsize=(15, 7.4), sharey=True)
for ax, s in zip(axes.flat, SEG):
    ax.axhline(HALF, color=muted, lw=1, ls=(0, (4, 3)), zorder=1)
    for f, name, col in FLY[::-1]:
        v = c[(s, f)]
        d = [a for a, _ in v]
        e = [min(b, YMAX * 1.2) for _, b in v]
        main = f == "e2c"
        ax.plot(d, e, color=col, lw=2.6 if main else 1.6, zorder=4 if main else 2, label=name,
                solid_capstyle="round")
        L = next((a for a, b in v if b > HALF), None)
        if L is not None:
            ax.plot([L], [HALF], "o", ms=8 if main else 6, color=col, mec="white", mew=2, zorder=5)
            if main:
                ax.annotate(f"{L:.0f} m", (L, HALF), textcoords="offset points", xytext=(-9, 9), ha="right",
                            fontsize=10, color=ink, fontweight="bold",
                            bbox=dict(boxstyle="round,pad=0.2", fc="white", ec="none", alpha=0.9), zorder=6)
        elif main:
            ax.annotate(f"> {d[-1]:.0f} m\n(chưa ra khỏi)", (min(d[-1], XMAX), HALF), textcoords="offset points",
                        xytext=(-4, 10), ha="right", fontsize=9.5, color=ink, fontweight="bold",
                        bbox=dict(boxstyle="round,pad=0.2", fc="white", ec="none", alpha=0.9), zorder=6)
    best = max(next(a for a, b in c[(s, f)] if b > HALF) for f, _, _ in FLY[1:])
    ax.set_title(f"Đoạn gió {s}  ·  đối thủ tốt nhất {best:.0f} m", fontsize=10.5, color=ink, loc="left")
    ax.set_xlim(0, XMAX)
    ax.set_xticks([0, 400, 800, 1200])
    ax.set_ylim(0, YMAX)
    ax.grid(color=grid, lw=0.8)
    for sp in ("top", "right"):
        ax.spines[sp].set_visible(False)
    for sp in ("left", "bottom"):
        ax.spines[sp].set_color(grid)
    ax.tick_params(colors=muted, labelsize=9, length=0)
for ax in axes[1]:
    ax.set_xlabel("Quãng đã bay từ lúc vào lượt cuối (mất GNSS) [m]", fontsize=9, color=muted)
for ax in axes[:, 0]:
    ax.set_ylabel("Sai số vị trí thật [m]", fontsize=9, color=muted)
axes[0, 0].text(XMAX * 0.98, HALF - 4, "mép hành lang 200 m", ha="right", va="top", fontsize=8.5, color=muted)
h, l = axes[0, 0].get_legend_handles_labels()
fig.legend(h[::-1], l[::-1], loc="upper center", ncol=4, frameon=False, fontsize=10, bbox_to_anchor=(0.5, 0.94))
fig.suptitle("Bay được bao xa trước khi lệch quá 100 m: 8 đoạn gió đo thật (chạy thử PV, Octave)",
             fontsize=13, color=ink, x=0.01, ha="left", y=0.99)
fig.tight_layout(rect=(0, 0, 1, 0.9), w_pad=2.0)
fig.savefig(OUT, dpi=160, facecolor="white")
print("wrote", OUT)
