# L31b diagnosis part (c): what happens in the 10 s before the true error first exceeds 5 m (and 10 m) after the entry, against the same quantities at every other 10 s window
# of the same flights (t in [10, 60] s). env: L31B_CSV. Error = estimate - truth; true wind only as a logged comparison after the flight.
import os
import numpy as np, pandas as pd
d = pd.read_csv(os.environ['L31B_CSV'])
rows = []; allw = []
for (ds, fl), g in d.groupby(['seed', 'flyer']):
    g = g.sort_values('t').reset_index(drop=True); t = g.t.values
    ep = np.hypot(g.ep_n, g.ep_e).values
    wt = np.c_[g.wt_n, g.wt_e]; wh = np.c_[g.wh_n, g.wh_e]
    def win(i):
        j = int(np.argmin(abs(t - (t[i] - 10))))
        return dict(dw_true=np.hypot(*(wt[i] - wt[j])), dw_est=np.hypot(*(wh[i] - wh[j])), dwerr=np.hypot(*((wh[i] - wt[i]) - (wh[j] - wt[j]))), d_napp=g.n_app[i] - g.n_app[j],
                    dtilt_err=np.degrees(np.hypot(g.th_n[i], g.th_e[i]) - np.hypot(g.th_n[j], g.th_e[j])), dgs=g.gs[i] - g.gs[j], growth=ep[i] - ep[j])
    for T in (5, 10):
        ex = np.where((t > 0) & (ep > T))[0]
        if len(ex) and t[ex[0]] >= 10:
            r = win(ex[0]); r.update(draw=ds, flyer=fl, level=T, t=t[ex[0]]); rows.append(r)
    for i in np.where((t >= 10) & (t <= 60))[0]:
        r = win(i); r.update(draw=ds, flyer=fl); allw.append(r)
R = pd.DataFrame(rows); A = pd.DataFrame(allw)
pd.set_option('display.width', 220)
print('crossings (n = %d):' % len(R)); print(R.groupby('level')[['t', 'dw_true', 'dw_est', 'dwerr', 'd_napp', 'dtilt_err', 'dgs', 'growth']].median().round(2))
print('all 10 s windows, t in [10, 60] s (n = %d):' % len(A)); print(A[['dw_true', 'dw_est', 'dwerr', 'd_napp', 'dtilt_err', 'dgs', 'growth']].median().round(2).to_frame().T)
print('share of 10 s windows with growth > 5 m: %.3f; of these, share with |d true wind| > its median: %.2f, with |d wind error| > its median: %.2f, with law updates (d_napp != 0): %.2f' % (
    (A.growth > 5).mean(), (A[A.growth > 5].dw_true > A.dw_true.median()).mean(), (A[A.growth > 5].dwerr > A.dwerr.median()).mean(), (A[A.growth > 5].d_napp != 0).mean()))
print('Spearman over all windows: growth vs dw_true %.2f, vs dwerr %.2f, vs |dtilt_err| %.2f' % (A.growth.corr(A.dw_true, method='spearman'), A.growth.corr(A.dwerr, method='spearman'), A.growth.corr(A.dtilt_err.abs(), method='spearman')))
