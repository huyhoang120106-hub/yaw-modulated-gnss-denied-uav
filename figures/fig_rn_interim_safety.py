"""Figure for the RN interim report (analysis/staged/env/RN_interim.md): mean safe distance and danger against the
corridor width W, own-bound stop (as shipped), on the 15 interim segments. Descriptive only.
Usage: python3 fig_rn_interim_safety.py <dir with the user's lh_features_*.csv> <out.png>
Reads only the user's tables (results/env/pre/), as rule 8 asks."""
import os
import sys

import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt  # noqa: E402
import numpy as np  # noqa: E402

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'experiments', 'ml'))
import lh_eval  # noqa: E402
import rn_eval  # noqa: E402
import rn_interim_eval  # noqa: E402

# flyer, label, colour (validated categorical slots 1-4, light), marker
# end-label vertical nudge (points) keeps the close pair apart
SERIES = [('e2cm', 'Của em (E2)', '#257de0', 'o', 0),
          ('e0cmq5', 'Bỏ luật E2, q của PX4', '#f47230', 's', 7),
          ('e0p60', 'PX4-style, cùng đường bay', '#00b894', '^', -7),
          ('iaert60q5', 'Lọc thích nghi tốt nhất (IAE)', '#f2a600', 'D', 0)]
TEXT, TEXT2, GRID = '#191919', '#666666', '#e6e6e6'


def main(d, out):
    x = rn_interim_eval.load(d)
    comp = [f for f in x.flyer.unique() if f != 'e2cm']
    seeds, cls, res = lh_eval.evaluate(x, reps=10, ours='e2cm', comp=comp, groups=rn_eval.day_groups())
    W = list(lh_eval.WV)
    fig, ax = plt.subplots(1, 2, figsize=(11, 4.4), dpi=200)
    for f, lab, col, mk, dy in SERIES:
        S = [res[(f, w)]['acc']['own']['S'].mean() for w in W]
        g = [100 * res[(f, w)]['acc']['own']['g'].mean() for w in W]
        print(f, 'S', np.round(S, 1), 'danger %', np.round(g, 1))
        for a, y in ((ax[0], S), (ax[1], g)):
            a.plot(W, y, color=col, lw=2, marker=mk, ms=7, mec='white', mew=1.2, label=lab, zorder=3)
        ax[0].annotate(lab, (W[-1], S[-1]), xytext=(8, dy), textcoords='offset points', va='center', fontsize=8.5,
                       color=TEXT)
    for a in ax:
        a.set_xscale('log')
        a.set_xticks(W)
        a.set_xticklabels([str(w) for w in W])
        a.minorticks_off()
        a.set_xlabel('Bề rộng hành lang W (m)', color=TEXT2)
        a.grid(True, color=GRID, lw=0.8)
        a.tick_params(colors=TEXT2, labelsize=9)
        for s in ('top', 'right'):
            a.spines[s].set_visible(False)
        for s in ('left', 'bottom'):
            a.spines[s].set_color('#bbbbbb')
    ax[0].set_xlim(17, 420)
    ax[0].set_ylim(bottom=0)
    ax[0].set_title('Quãng an toàn trung bình (m), càng cao càng tốt', fontsize=10.5, color=TEXT, loc='left')
    ax[1].set_ylim(-3, 100)
    ax[1].set_title('Tỉ lệ dừng quá lối ra (%), càng thấp càng tốt', fontsize=10.5, color=TEXT, loc='left')
    ax[1].legend(frameon=False, fontsize=8.5, loc='upper left')
    ax[1].text(0.02, 0.60, '15 chuyến mỗi điểm: 1 lần = 6,7 %', transform=ax[1].transAxes, ha='left', va='top',
               fontsize=8, color=TEXT2)
    fig.suptitle('Sơ bộ: 15 đoạn gió đo thật (15 ngày), mô phỏng 2D, mỗi bộ lọc dừng theo cận 95 % của chính nó',
                 fontsize=10, color=TEXT2, x=0.01, ha='left')
    fig.tight_layout(rect=(0, 0, 1, 0.95))
    fig.savefig(out, facecolor='white')
    print('wrote', out, '|', len(seeds), 'segments')


if __name__ == '__main__':
    main(*sys.argv[1:])
