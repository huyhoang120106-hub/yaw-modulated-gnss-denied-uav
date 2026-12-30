# L31b diagnosis (analysis/staged/env/L31b_diag.md) parts (b)-(c): one table over all flights of the budget CSV (diag_l31b_budget.m): true exit distance of the Octave flight
# (distance from the entry to the first 1 Hz sample with true error > 10 m, as P3N_EXPORT_EVAL's L with W 20) next to the S7 (MATLAB) L20 of the same segment and flyer,
# and the share of each model term in the velocity error over [2, 20] s after the entry (projection on the smoothed velocity error; shares sum to about 1; the terms cancel, so no counterfactual per term is formed).
# env: L31B_CSV, L31_FEATURES_DIR (s7_features.csv), optional L31B_WIN="2,20". Truth appears only as error columns computed after the flight. Error = estimate - truth.
import os
import numpy as np, pandas as pd
d = pd.read_csv(os.environ['L31B_CSV'])
ft = pd.read_csv(os.path.join(os.environ['L31_FEATURES_DIR'], 's7_features.csv')).set_index(['seed', 'flyer'])
w0, w1 = [float(x) for x in os.environ.get('L31B_WIN', '2,20').split(',')]
def lp(t, x, tw):
    out = np.zeros_like(x)
    for i in range(len(t)):
        m = (t > t[i] - tw) & (t <= t[i]); out[i] = x[m].mean(axis=0)
    return out
rows = []
for (ds, fl), g in d.groupby(['seed', 'flyer']):
    g = g.sort_values('t').reset_index(drop=True); t = g.t.values
    seg = 94000 + int(ds) % 1000
    ep = np.c_[g.ep_n, g.ep_e]; en = np.hypot(*ep.T)
    pt = np.c_[g.pt_n, g.pt_e]; k0 = np.where(t <= 0)[0][-1]
    dk = np.hypot(*(pt - pt[k0]).T)
    after = np.where(t > 0)[0]
    ex = after[en[after] > 10]
    L20 = dk[ex[0]] if len(ex) else np.nan; tex = t[ex[0]] if len(ex) else np.nan
    ev = np.c_[g.ev_n, g.ev_e]; evl = lp(t, ev, 5.0)
    wt = np.c_[g.wt_n, g.wt_e]; wh = np.c_[g.wh_n, g.wh_e]; wlp = lp(t, wt, 20.0)
    G = np.stack([np.c_[g.G11, g.G12], np.c_[g.G21, g.G22]], axis=1); Gi = np.array([np.linalg.pinv(x) for x in G])
    qs = {}
    for k in ['att', 'law', 'kd', 'wind', 'attd', 'ba']:
        a = lp(t, np.c_[g[f'{k}_n'], g[f'{k}_e']], 5.0); qs[k] = -np.einsum('ijk,ik->ij', Gi, a)
    qs['wind_mean'] = lp(t, wh - wlp, 5.0); qs['wind_gust'] = lp(t, wlp - wt, 5.0)
    m = (t >= w0) & (t <= w1)
    den = (evl[m] ** 2).sum()
    sh = {k: (qs[k][m] * evl[m]).sum() / den for k in qs}
    sh['sum'] = sum(sh[k] for k in ['att', 'law', 'kd', 'wind', 'attd', 'ba'])
    def err_at(T): return en[int(np.argmin(abs(t - T)))]
    row = dict(draw=int(ds), seg=seg, flyer=fl, L20_oct=L20, t_exit=tex, ep0=en[k0], e10=err_at(10), e20=err_at(20), e30=err_at(30), e60=err_at(60),
               evl=np.hypot(*evl[m].mean(axis=0)), evl_rms=np.sqrt((np.hypot(*evl[m].T) ** 2).mean()), **{'sh_' + k: v for k, v in sh.items()},
               tilt_deg=np.degrees(np.hypot(g.th_n, g.th_e)[m].mean()), yaw_deg=np.degrees(abs(g.th_d)[m].mean()), baz=abs(g.ba_z[m]).mean(),
               wind_entry=np.hypot(*(wh - wlp)[k0]), sig=g.law_sig[k0], T=g.law_T[k0], q=g.law_q[k0], gs=g.gs[m].mean(), tilt_true=np.degrees(g.tilt[m].mean()))
    for fl2 in ('e2cm3', 'e0cm3', 'e0p_def'):
        if fl == fl2 and (seg, fl) in ft.index: row['L20_s7'] = ft.loc[(seg, fl), 'L20']
    rows.append(row)
R = pd.DataFrame(rows).sort_values(['seg', 'flyer', 'draw'])
pd.set_option('display.width', 250); pd.set_option('display.max_columns', 60)
print(R[['draw', 'seg', 'flyer', 'L20_oct', 'L20_s7', 't_exit', 'ep0', 'e10', 'e20', 'e30', 'e60', 'sig', 'T', 'q']].round(1).to_string(index=False))
print(R[['draw', 'flyer', 'evl_rms'] + [c for c in R.columns if c.startswith('sh_')] + ['tilt_deg', 'yaw_deg', 'baz', 'wind_entry']].round(2).to_string(index=False))
print('median shares by flyer:'); print(R.groupby('flyer')[[c for c in R.columns if c.startswith('sh_')]].median().round(2))
R.to_csv(os.environ.get('L31B_OUT', 'l31b_summary.csv'), index=False)
