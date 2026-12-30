# L31b diagnosis (analysis/staged/env/L31b_diag.md) part (c): reads the budget CSV of diag_l31b_budget.m (1 Hz rows, flights as saved by diag_l31b_run.m)
# and prints per flight: errors at fixed times after the final entry (t = 0), the exact split of the velocity error ev = (wbar_hat + wg_hat - w_lp) + (airspeed error),
# the split of the wind error into "already present at the entry" and "changed after the entry", the quasi-static attribution of the velocity error to the model terms,
# and the largest 5 s growth with the events around it.  env: L31B_CSV, optionally L31B_TW (smoothing window of the true wind, s, default 20).
# Truth appears only as error columns computed after the flight (CLAUDE.md rule 5).  Sign convention: error = estimate - truth.
import os
import numpy as np, pandas as pd
d = pd.read_csv(os.environ['L31B_CSV']); TW = float(os.environ.get('L31B_TW', 20))
nrm = lambda a, b: np.hypot(a, b)
def lp(t, x, tw):
    # causal running mean of x over (t - tw, t]
    out = np.zeros_like(x)
    for i in range(len(t)):
        m = (t > t[i] - tw) & (t <= t[i]); out[i] = x[m].mean(axis=0)
    return out
rows = []
for (seed, fl), g in d.groupby(['seed', 'flyer']):
    g = g.sort_values('t').reset_index(drop=True); t = g.t.values
    ep = np.c_[g.ep_n, g.ep_e]; ev = np.c_[g.ev_n, g.ev_e]
    wt = np.c_[g.wt_n, g.wt_e]; wh = np.c_[g.wh_n, g.wh_e]; wb = np.c_[g.wbar_n, g.wbar_e]
    wlp = lp(t, wt, TW)
    dwind = wh - wlp                       # estimate's total wind - smoothed true wind
    dair = ev - dwind                      # the rest: airspeed (v - w_smoothed) error, includes the vehicle's response to unmodelled gusts
    # quasi-static attribution: 0 = G ev + sum a_k  ->  ev_k = - G^-1 a_k  (a_k sampled at 1 Hz, smoothed 5 s)
    G = np.stack([np.c_[g.G11, g.G12], np.c_[g.G21, g.G22]], axis=1)
    Gi = np.array([np.linalg.pinv(G[i]) for i in range(len(g))])
    comps = {'tilt': ['att'], 'law': ['law'], 'kd': ['kd'], 'wind': ['wind'], 'attd': ['attd'], 'ba': ['ba']}
    qs = {}
    for k, parts in comps.items():
        a = sum(np.c_[g[f'{p}_n'], g[f'{p}_e']] for p in parts)
        a = lp(t, a, 5.0)
        qs[k] = -np.einsum('ijk,ik->ij', Gi, a)
    # the wind part (a_wind ~ -G (w_hat - w_true)) quasi-static ev = lp5(w_hat - w_true) = lp5(w_hat - w_lp) [mean-wind error] + lp5(w_lp - w_true) [gust deviation]
    qs['wind_mean'] = lp(t, wh - wlp, 5.0); qs['wind_gust'] = lp(t, wlp - wt, 5.0)
    qs['drag'] = qs['law'] + qs['kd'] + qs['wind']
    ep_n = nrm(ep[:, 0], ep[:, 1]); i0 = int(np.argmin(abs(t)))
    jj = np.where(t >= 0)[0]
    t5 = t[jj][np.argmax(ep_n[jj] > 5)] if (ep_n[jj] > 5).any() else np.nan
    t10 = t[jj][np.argmax(ep_n[jj] > 10)] if (ep_n[jj] > 10).any() else np.nan
    print(f'=== {fl} {seed}: ep(0) {ep_n[i0]:.2f} m, |ev(0)| {nrm(*ev[i0]):.2f} m/s, t(5 m) {t5}, t(10 m) {t10}, mean tilt {np.degrees(g.tilt[jj].mean()):.1f} deg, gs {g.gs[jj].mean():.2f} m/s, law at entry sig {g.law_sig[i0]:.2f} T {g.law_T[i0]:.1f} q {g.law_q[i0]:.3f}')
    for T in (5, 10, 15, 20, 30, 45, 60):
        i = int(np.argmin(abs(t - T)))
        if abs(t[i] - T) > 1: continue
        m = (t >= 0) & (t <= t[i])
        ip = lambda x: np.trapezoid(x[m], t[m], axis=0)
        P_w, P_a, P_ev = ip(dwind), ip(dair), ip(ev)
        dw0 = dwind[i0]; dwT = dwind[i]
        chg = dwT - dw0                     # wind error change since the entry (true wind moved while the estimate is frozen)
        print(f'  t{T:3d}: ep {ep_n[i]:5.1f} | ev {nrm(*ev[i]):4.2f} = wind {nrm(*dwT):4.2f} + air {nrm(*dair[i]):4.2f} (vec) | wind err at entry {nrm(*dw0):4.2f}, now {nrm(*dwT):4.2f}, change {nrm(*chg):4.2f} '
              f'| int ev {nrm(*P_ev):5.1f} int wind {nrm(*P_w):5.1f} int air {nrm(*P_a):5.1f} init {nrm(*ep[i0]):4.1f} | closure ep-ep0 {nrm(*(ep[i]-ep[i0])):5.1f} '
              f'| ev(lp5) {nrm(*lp(t, ev, 5.0)[i]):4.2f} ; qs: tilt {nrm(*qs["tilt"][i]):4.2f} law {nrm(*qs["law"][i]):4.2f} kd {nrm(*qs["kd"][i]):4.2f} wind {nrm(*qs["wind"][i]):4.2f} (mean {nrm(*qs["wind_mean"][i]):4.2f} gust {nrm(*qs["wind_gust"][i]):4.2f}) attd {nrm(*qs["attd"][i]):4.2f} ba {nrm(*qs["ba"][i]):4.2f} sum {nrm(*(qs["drag"][i] + qs["tilt"][i] + qs["attd"][i] + qs["ba"][i])):4.2f} '
              f'| tilt err {np.degrees(nrm(g.th_n[i], g.th_e[i])):4.2f} deg yaw err {np.degrees(g.th_d[i]):5.2f} deg ba err {nrm(g.ba_x[i], g.ba_y[i]):.2f}/{g.ba_z[i]:.2f}')
        rows.append(dict(seed=seed, flyer=fl, T=T, ep=ep_n[i], ev=nrm(*ev[i]), wind=nrm(*dwT), air=nrm(*dair[i]), wind0=nrm(*dw0), chg=nrm(*chg), int_wind=nrm(*P_w), int_air=nrm(*P_a), ep0=nrm(*ep[i0]),
                         evl=nrm(*lp(t, ev, 5.0)[i]), q_tilt=nrm(*qs['tilt'][i]), q_law=nrm(*qs['law'][i]), q_kd=nrm(*qs['kd'][i]), q_wind=nrm(*qs['wind'][i]), q_wmean=nrm(*qs['wind_mean'][i]), q_wgust=nrm(*qs['wind_gust'][i]), q_attd=nrm(*qs['attd'][i]), q_ba=nrm(*qs['ba'][i]), q_sum=nrm(*(qs['drag'][i] + qs['tilt'][i] + qs['attd'][i] + qs['ba'][i]))))
    if (t >= 0).sum() > 6:
        k5 = np.where(t >= 5)[0]
        dj = np.array([ep_n[i] - ep_n[np.argmin(abs(t - (t[i] - 5)))] for i in k5])
        j = k5[int(np.argmax(dj))]
        j5 = int(np.argmin(abs(t - (t[j] - 5))))
        print(f'  largest 5 s growth {dj.max():.1f} m ending t={t[j]:.0f}: true tilt {np.degrees(g.tilt[j]):.1f} deg, |w_true| {g.wt_abs[j]:.1f} (5 s earlier {g.wt_abs[j5]:.1f}), '
              f'|w_lp change over the 5 s| {nrm(*(wlp[j]-wlp[j5])):.2f}, wind est err {nrm(*dwind[j]):.2f}, n_app {g.n_app[j5]:.0f}->{g.n_app[j]:.0f}, law sig {g.law_sig[j]:.2f}')
pd.DataFrame(rows).to_csv(os.environ.get('L31B_OUT', 'l31b_c_rows.csv'), index=False)
