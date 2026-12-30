# L31d part 2: per-second error of the three flyers after the entry, strapdown-equivalent acceleration error, wind change vs estimate (from diag_l31d_series.m CSVs).
# env: L31D_SER (concatenated series CSVs, one header). Error = estimate - truth. Prints medians over the six seeds (interpolated per flight at the listed times).
import os
import numpy as np, pandas as pd
d = pd.read_csv(os.environ['L31D_SER'])
d['ev'] = np.hypot(d.ev_n, d.ev_e); d['ep'] = np.hypot(d.ep_n, d.ep_e); d['th'] = np.degrees(np.hypot(d.th_n, d.th_e))
Ts = [1, 2, 3, 5, 7, 10, 12, 15, 20, 25, 30, 40, 60]
print('t after entry', Ts)
for f in ['e2cm3', 'e0cm3', 'e0p_def']:
    A = []; B = []
    for s, g in d[d.flyer == f].groupby('seed'):
        g = g.sort_values('t'); A.append([np.interp(T, g.t, g.ev) for T in Ts]); B.append([np.interp(T, g.t, g.ep) for T in Ts])
    print(f, 'median |ev| [m/s]', np.round(np.median(A, 0), 2)); print(f, 'median |ep| [m]  ', np.round(np.median(B, 0), 1))
print('time to first true error > 10 m (W 20), distance, mean speed:')
rows = []
for (s, f), g in d.groupby(['seed', 'flyer']):
    g = g.sort_values('t'); k0 = np.where(g.t.values <= 0)[0][-1]
    dist = np.hypot(g.pt_n.values - g.pt_n.values[k0], g.pt_e.values - g.pt_e.values[k0])
    i = np.where((g.t.values > 0) & (g.ep.values > 10))[0][0]
    rows.append(dict(seed=s, flyer=f, texit=g.t.values[i], L20=dist[i], v=dist[i] / g.t.values[i]))
R = pd.DataFrame(rows)
print(R.pivot(index='flyer', columns='seed', values='texit').round(1).to_string()); print(R.groupby('flyer')[['texit', 'L20', 'v']].median().round(2))
print('strapdown-equivalent horizontal acceleration error (mean over -10..+10 s), tilt error [deg], horizontal accelerometer-bias error:')
rows = []
for (s, f), g in d.groupby(['seed', 'flyer']):
    g = g.sort_values('t'); m = (g.t >= -10) & (g.t <= 10)
    rows.append(dict(seed=s, flyer=f, ains=np.hypot((g.a_att_n + g.a_bias_n)[m].mean(), (g.a_att_e + g.a_bias_e)[m].mean()),
                     att=np.hypot(g.a_att_n[m].mean(), g.a_att_e[m].mean()), bias=np.hypot(g.a_bias_n[m].mean(), g.a_bias_e[m].mean()),
                     tilt=np.degrees(np.hypot(g.th_n[m].mean(), g.th_e[m].mean())), baxy=np.hypot(g.bae_x[m].mean(), g.bae_y[m].mean())))
R = pd.DataFrame(rows); print(R.groupby('flyer')[['ains', 'att', 'bias', 'tilt', 'baxy']].median().round(3))
print('true wind change vs estimated wind change over 10 s (E2), |dw| true / |dw| estimate:')
for s, g in d[d.flyer == 'e2cm3'].groupby('seed'):
    g = g.sort_values('t'); m = (g.t >= -20) & (g.t <= 0)
    w0 = np.array([g.wt_n[m].mean(), g.wt_e[m].mean()]); h0 = np.array([g.wh_n[m].mean(), g.wh_e[m].mean()])
    w = np.array([np.interp(10, g.t, g.wt_n), np.interp(10, g.t, g.wt_e)]); h = np.array([np.interp(10, g.t, g.wh_n), np.interp(10, g.t, g.wh_e)])
    print(s, round(float(np.hypot(*(w - w0))), 2), round(float(np.hypot(*(h - h0))), 2))
