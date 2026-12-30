"""Figure: the RD decision on new seeds (block G 92501-92550): E1hd / best competitor per cell, W 20 and W 50.

Source: analysis/staged/env/RD_decision_output.txt, the summary printed by rh_summary('decide') from
results/env/rhg_*.mat (CLAUDE.md rule 8: figures only from results; this reads the committed print of them).
Paired Hodges-Lehmann ratio with its 95 % CI; filled marker = CI above 1 (a win), hollow = not.
Run from the repository root: python3 figures/fig_rd_decision.py
"""
import re
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

SRC = "analysis/staged/env/RD_decision_output.txt"
OUT = "figures/fig_rd_decision.png"
ROW = re.compile(r"^(light|moderate) (vr\w+)?\s*W(20|50): (\S+) (\d+) \| (\d+) \| (\d+) \| (\d+);\s+"
                 r"([\d.]+) \[([\d.]+),([\d.]+)\]")
VIB = {"vrlo": "rung thấp", "vrmid": "rung TB", "vrhi": "rung cao"}
WIND = {"light": "gió nhẹ", "moderate": "gió TB"}

rows, cur = [], None
for line in open(SRC, encoding="utf-8"):
    s = line.strip()
    m = re.match(r"^(light|moderate) (vr\w+)\s+W", s)
    if m:
        cur = (m.group(1), m.group(2))
    elif s.startswith("W50:") and cur:
        s = f"{cur[0]} {cur[1]} {s}"
    else:
        continue
    m = ROW.match(s)
    if m:
        rows.append(dict(wind=m.group(1), vib=m.group(2) or cur[1], W=int(m.group(3)), best=m.group(4),
                         Lb=int(m.group(5)), Ld=int(m.group(8)), hl=float(m.group(9)),
                         lo=float(m.group(10)), hi=float(m.group(11))))

order = [("light", "vrlo"), ("light", "vrmid"), ("light", "vrhi"),
         ("moderate", "vrlo"), ("moderate", "vrmid"), ("moderate", "vrhi")]
ink, muted, grid, blue = "#1f1f1e", "#6b6a64", "#e4e2dc", "#2a78d6"
fig, axes = plt.subplots(1, 2, figsize=(10, 4.2), sharey=True)
for ax, W in zip(axes, (20, 50)):
    for i, key in enumerate(order):
        r = next(x for x in rows if (x["wind"], x["vib"]) == key and x["W"] == W)
        y = len(order) - 1 - i
        win = r["lo"] > 1
        ax.plot([r["lo"], r["hi"]], [y, y], color=blue, lw=2, solid_capstyle="round", zorder=2)
        ax.plot(r["hl"], y, "o", ms=9, mfc=blue if win else "white", mec=blue, mew=2, zorder=3)
        ax.text(r["hi"] + 0.03, y, f"{r['hl']:.2f}   ({r['Ld']} m vs {r['Lb']} m)", va="center",
                fontsize=8.5, color=ink if win else muted)
    ax.axvline(1, color=muted, lw=1, ls="--", zorder=1)
    ax.set_xlim(0.85, 2.25)
    ax.set_title(f"Hành lang W = {W} m (sai số cho phép ≤ {W // 2} m)", fontsize=10.5, color=ink, loc="left")
    ax.set_xlabel("E1hd / đối thủ tốt nhất (HL, 95 % CI; > 1 = E1hd bay xa hơn)", fontsize=9, color=muted)
    ax.grid(axis="x", color=grid, lw=0.8)
    for sp in ("top", "right", "left"):
        ax.spines[sp].set_visible(False)
    ax.spines["bottom"].set_color(grid)
    ax.tick_params(colors=muted, labelsize=9, length=0)
axes[0].set_yticks(range(len(order)))
axes[0].set_yticklabels([f"{WIND[w]}, {VIB[v]}" for w, v in reversed(order)], fontsize=9.5, color=ink)
wins = {W: sum(1 for x in rows if x["W"] == W and x["lo"] > 1) for W in (20, 50)}
fig.suptitle(f"E1hd so với đối thủ mạnh nhất trên seed mới: thắng {wins[20]}/6 ô ở W 20, {wins[50]}/6 ô ở W 50, "
             "không thua ô nào", fontsize=11.5, color=ink, x=0.01, ha="left")
fig.text(0.01, 0.005, "Chấm đặc = thắng chắc (cận dưới CI > 1); chấm rỗng = chưa chắc. Trong ngoặc: L* trung vị "
         "của E1hd và của đối thủ tốt nhất (IAE-R / VB). 50 seed mỗi ô (moderate: 47), seed 92501-92550.",
         fontsize=8, color=muted)
fig.tight_layout(rect=(0, 0.04, 1, 0.95))
fig.savefig(OUT, dpi=200, facecolor="white")
print(OUT, len(rows), "rows")
