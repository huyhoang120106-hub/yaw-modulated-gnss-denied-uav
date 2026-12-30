"""REH stage 1 (analysis/staged/env/REH_criteria.md): RF's replay on the development half with the table of rehearsal cuts. The RF files are not changed.
  python3 -I reh_fetch.py --part 3 --nparts 40 --out DIR             the logs of one job, converted
  python3 -I reh_fetch.py --join 'rows/*.csv' --table OUT.csv.gz     one table
  python3 -I reh_fetch.py --plan 40 | --selftest"""
import argparse
import glob
import os
import subprocess
import sys
import urllib.request

import pandas as pd

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rf_fetch as F  # noqa: E402
import ss_fetch as S  # noqa: E402

T_OUT, STEP, N_REH, T_MIN = 60.0, 30.0, 8, 150.0      # CHECK: REH_criteria.md Section 2: [s] length of a rehearsal, spacing, number per target, shortest flight before one
N_AGAIN = 5                                           # CHECK: Section 5, C1: logs whose targets are replayed again
FLYERS = ['e2cm5', 'e0cm5_dev', 'iaer1005', 'vb5_q05', 'e0p_def', 'crc5x_pool']      # CHECK: Section 2


def rehearsals(cut, t_pre):
    """Rehearsal cuts of a target, earliest first."""
    return [round(cut - T_OUT - STEP*i, 3) for i in reversed(range(N_REH)) if t_pre - T_OUT - STEP*i >= T_MIN - 1e-6]


def chunks(t):
    """[(name, log_id, cuts)]: one per target with its rehearsals not listed before, and the targets of the first N_AGAIN logs once more. name = <log_id>__r<k> or __t."""
    out = []
    for n, (i, g) in enumerate(t.groupby('log_id', sort=True)):
        seen = set()
        if n < N_AGAIN:
            out.append((i + '__t', i, list(g.cut)))
        for k, r in enumerate(g.sort_values('cut').itertuples()):
            c = [x for x in rehearsals(r.cut, r.t_pre) if x not in seen]; seen |= set(c)
            if c:
                out.append((f'{i}__r{k}', i, c))
    return out


def parts(ch, n):
    """Longest first, always to the job with the least work (time grows with the flight before the cut)."""
    cost = lambda c: 60 + sum(.032*(x + T_OUT) + 6 for x in c[2])*len(FLYERS); P = [[0., []] for _ in range(n)]
    for c in sorted(ch, key=lambda c: (-cost(c), c[0])):
        p = min(P, key=lambda p: p[0]); p[0] += cost(c); p[1].append(c)
    return P


def selftest():
    t = pd.DataFrame(dict(log_id=['a', 'a', 'b', 'c'], cut=[302., 400., 700., 1200.], t_pre=[300., 398., 698., 298.]))
    c = {n: x for n, _, x in chunks(t)}; P = parts(chunks(t), 2); names = sorted(x[0] for p in P for x in p[1])
    ok = [rehearsals(302., 300.) == [152., 182., 212., 242.], len(rehearsals(700., 698.)) == 8 and rehearsals(700., 698.)[-1] == 640., all(x + T_OUT <= 700 for x in rehearsals(700., 698.)),
          c['a__r1'] == [160., 190., 220., 250., 280., 310., 340.], c['a__t'] == [302., 400.], names == sorted(c), abs(P[0][0] - P[1][0]) < max(P[0][0], P[1][0]), rehearsals(1200., 298.)[0] == 1080.]
    print('reh_fetch selftest: ' + (f'ALL PASS ({len(ok)})' if all(ok) else f'FAIL {[i for i, r in enumerate(ok) if not r]}')); return 0 if all(ok) else 1


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('--part', type=int); ap.add_argument('--nparts', type=int); ap.add_argument('--out'); ap.add_argument('--join', nargs='*'); ap.add_argument('--table'); ap.add_argument('--plan', type=int); ap.add_argument('--selftest', action='store_true')
    a = ap.parse_args()
    if a.selftest:
        return selftest()
    if not S.rf_unchanged():
        print('refused: the replay code or a filter is not the one frozen for RF'); return 1
    t = F.table('dev'); ch = chunks(t)
    if a.plan:
        P = parts(ch, a.plan); print(f'{len(t)} targets, {sum(len(c[2]) for c in ch if "__r" in c[0])} rehearsal cuts, {len(ch)} chunks; hours per job {min(p[0] for p in P)/3600:.1f} to {max(p[0] for p in P)/3600:.1f}, all {sum(p[0] for p in P)/3600:.0f}'); return 0
    if a.table:
        r = pd.concat([pd.read_csv(f) for x in a.join for f in sorted(glob.glob(x))], ignore_index=True).rename(columns={'log_id': 'name', 'cut': 'k'})
        w = pd.DataFrame([(n, i, k + 1, c, f) for n, i, cs in ch for k, c in enumerate(cs) for f in FLYERS], columns=['name', 'log_id', 'k', 'cut', 'flyer'])
        m = w.merge(r, on=['name', 'k', 'flyer'], how='outer', indicator=True); ok = (m._merge == 'both').all() and len(m) == len(w)
        print(f'{len(w)} rows planned, {len(r)} found; missing {int((m._merge == "left_only").sum())}, not planned {int((m._merge == "right_only").sum())}')
        m.drop(columns=['_merge', 'k']).to_csv(a.table, index=False); return 0 if ok else 1
    os.makedirs(a.out, exist_ok=True); mine = parts(ch, a.nparts)[a.part - 1][1]
    for i in sorted({c[1] for c in mine}):
        f = os.path.join(a.out, i + '.ulg')
        for k in range(4):
            try:
                urllib.request.urlretrieve(f'https://cdn.logs.px4.io/{i}.ulg', f); break
            except OSError as e:
                if k == 3:
                    raise
                print('again:', type(e).__name__)
        for n, _, cuts in (c for c in mine if c[1] == i):
            subprocess.run([sys.executable, '-I', os.path.join(F.ROOT, 'experiments', 'rp', 'rf_convert.py'), f, os.path.join(a.out, n + '.mat'), '--cuts', *map(str, cuts)], check=True)
        os.remove(f)
    print(len(mine), 'chunks converted')
    return 0


if __name__ == '__main__':
    sys.exit(main())
