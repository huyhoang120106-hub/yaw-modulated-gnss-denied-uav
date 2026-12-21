# L31b diagnosis part (c): time series of the quasi-static velocity-error terms (N, E) of one flight, 2 s steps (same definitions as l31b_summary.py).
# env: L31B_CSV; args: draw-seed flyer [t_end]. Error = estimate - truth.
import os, sys
import numpy as np, pandas as pd
d = pd.read_csv(os.environ['L31B_CSV']); ds = int(sys.argv[1]); fl = sys.argv[2]; tend = float(sys.argv[3]) if len(sys.argv) > 3 else 30
g = d[(d.seed == ds) & (d.flyer == fl)].sort_values('t').reset_index(drop=True); t = g.t.values
def lp(t, x, tw):
    out = np.zeros_like(x)
    for i in range(len(t)):
        m = (t > t[i] - tw) & (t <= t[i]); out[i] = x[m].mean(axis=0)
    return out
ev = lp(t, np.c_[g.ev_n, g.ev_e], 5.0)
G = np.stack([np.c_[g.G11, g.G12], np.c_[g.G21, g.G22]], axis=1); Gi = np.array([np.linalg.pinv(x) for x in G])
qs = {k: -np.einsum('ijk,ik->ij', Gi, lp(t, np.c_[g[f'{k}_n'], g[f'{k}_e']], 5.0)) for k in ['att', 'law', 'kd', 'wind', 'attd', 'ba']}
wt = np.c_[g.wt_n, g.wt_e]; wh = np.c_[g.wh_n, g.wh_e]; wlp = lp(t, wt, 20.0)
qs['wmean'] = lp(t, wh - wlp, 5.0); qs['wgust'] = lp(t, wlp - wt, 5.0)
print('t  ep(N,E)  ev_lp5(N,E) | att  law  wind(=mean+gust) ba  [N,E]  | wind mean  gust')
for i in range(len(t)):
    if t[i] < -2 or t[i] > tend or (i % 2): continue
    f = lambda v: f'({v[0]:5.2f},{v[1]:5.2f})'
    print(f'{t[i]:5.1f} ({g.ep_n[i]:5.1f},{g.ep_e[i]:5.1f}) {f(ev[i])} | att {f(qs["att"][i])} law {f(qs["law"][i])} wind {f(qs["wind"][i])} ba {f(qs["ba"][i])} | mean {f(qs["wmean"][i])} gust {f(qs["wgust"][i])}')
