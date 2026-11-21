"""Figure (lines): median safe distance L* against the vibration level, per flyer, for light / moderate wind and
W 20 / W 50, on the new seeds (block G). Source: analysis/staged/env/RD_decision_medians.csv (the medians printed by
rh_summary('decide') from results/env/rhg_*.mat). Run from the repository root: python3 figures/fig_rd_lines.py
"""
import csv
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

SRC = "analysis/staged/env/RD_decision_medians.csv"
OUT = "figures/fig_rd_lines.png"
rows = list(csv.DictReader(l for l in open(SRC, encoding="utf-8") if not l.startswith("#")))
vib = ["low", "mid", "high"]
vib_vi = ["rung thấp", "rung TB", "rung cao"]
fly = ["E1hd", "E1h", "IAE-R", "IAE-R(s)", "VB", "VB(s)"]
col = {"E1hd": "#2a78d6", "E1h": "#6250d6", "IAE-R": "#eb6834", "IAE-R(s)": "#1baf7a", "VB": "#eda100",
       "VB(s)": "#e87ba4"}
ink, muted, grid = "#1f1f1e", "#6b6a64", "#e4e2dc"
fig, axes = plt.subplots(2, 2, figsize=(10, 7.2))
for r, W in enumerate((20, 50)):
    for c, wind in enumerate(("light", "moderate")):
        ax = axes[r, c]
        for f in fly[::-1]:
            y = [float(next(x for x in rows if x["wind"] == wind and x["vib"] == v and int(x["W"]) == W)[f])
                 for v in vib]
            main = f == "E1hd"
            ax.plot(range(3), y, "-o", color=col[f], lw=3 if main else 1.6, ms=8 if main else 5,
                    mec="white", mew=1.5, zorder=4 if main else 2, label=f)
            if main:
                for i, v in enumerate(y):
                    ax.annotate(f"{v:.0f}", (i, v), textcoords="offset points", xytext=(0, 9), ha="center",
                                fontsize=9, color=ink, fontweight="bold")
        ax.set_xticks(range(3))
        ax.set_xticklabels(vib_vi, fontsize=9.5, color=ink)
        ax.set_xlim(-0.3, 2.3)
        ax.set_title(f"{'Gió nhẹ' if wind == 'light' else 'Gió trung bình'}, hành lang W = {W} m",
                     fontsize=10.5, color=ink, loc="left")
        if c == 0:
            ax.set_ylabel("Khoảng cách an toàn L* trung vị [m]", fontsize=9, color=muted)
        ax.grid(axis="y", color=grid, lw=0.8)
        for sp in ("top", "right"):
            ax.spines[sp].set_visible(False)
        for sp in ("left", "bottom"):
            ax.spines[sp].set_color(grid)
        ax.tick_params(colors=muted, labelsize=9, length=0)
        lo, hi = ax.get_ylim()
        ax.set_ylim(min(0, lo), hi * 1.08)
h, l = axes[0, 0].get_legend_handles_labels()
fig.legend(h[::-1], l[::-1], loc="upper center", ncol=6, frameon=False, fontsize=9.5, bbox_to_anchor=(0.5, 0.955))
fig.suptitle("Bay được bao xa sau khi mất GNSS: E1hd (xanh đậm) so với các đối thủ, trên seed mới",
             fontsize=12, color=ink, x=0.01, ha="left")
fig.text(0.01, 0.005, "Trung vị L* (quãng đường tới khi sai số vị trí vượt W/2), 50 seed mỗi ô (gió TB: 47), "
         "seed 92501-92550. E1h = thuật toán trước khi thêm diễn tập và bù trôi.", fontsize=8, color=muted)
fig.tight_layout(rect=(0, 0.02, 1, 0.935))
fig.savefig(OUT, dpi=200, facecolor="white")
print(OUT)
