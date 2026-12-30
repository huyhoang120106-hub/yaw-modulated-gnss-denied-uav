"""RL (analysis/staged/env/RL_criteria.md): the wind law of E2 on real Matrice 100 flights, with GNSS cut in replay.
Before the cut: observed wind = GNSS velocity minus the air velocity given by the accelerometer and a linear drag law; the law (sig, T, q, sn) is fitted as
estimator/e2_wind_law.m does (same lags, pair minimum, T grid). After the cut: horizontal position from the held wind, accelerometer and gyro only (the vertical
velocity, a barometer quantity, is taken from the log). The error is taken against the logged GNSS/INS position. The anemometer is not used.
  python3 -I m100_eval.py cal  DIR OUT.json            drag, bias and the fixed 'dev' law and scales, dev days only
  python3 -I m100_eval.py run  DIR dev|test CAL.json OUT.csv
  python3 -I m100_eval.py judge OUT.csv CAL.json"""
import json, pathlib, sys
import numpy as np, pandas as pd
from scipy.optimize import nnls
from scipy.stats import spearmanr
G = 9.80                       # m/s^2, local gravity (Pittsburgh); |f| at rest 9.80-9.81
T3 = np.array([[0, 1, 0], [1, 0, 0], [0, 0, -1.]])   # logged ENU / (y, x, -z) axes -> NED / FRD (found on dev: residual 0.1 m/s^2, others >= 0.4)
M0 = 3.680                     # kg, take-off mass without payload (paper)
LAG = [1, 2, 3, 5, 7, 10, 15, 20, 30, 45, 60, 90, 120, 180, 240, 300]; NPAIR = 30      # e1g_params.m e2_lags, e2_npair
TG = np.logspace(np.log10(0.5), np.log10(300), 200)                                     # e1g_params.m sf_T
H = (10, 20, 30, 60); PRE = 60; STEP = 20; HMIN = 10.      # s, s, s, m
PX4 = (0., 1., 0.05)           # fixed wind process with PX4's default density EKF2_WIND_NSD 0.05
FL = pd.read_csv(pathlib.Path(__file__).resolve().parents[2]/'data/m100_flights.csv').set_index('flight')

def quat(q):
    q = q/np.linalg.norm(q, axis=1, keepdims=True); w, x, y, z = q.T
    return np.stack([np.stack([1-2*(y*y+z*z), 2*(x*y-w*z), 2*(x*z+w*y)], -1), np.stack([2*(x*y+w*z), 1-2*(x*x+z*z), 2*(y*z-w*x)], -1),
                     np.stack([2*(x*z-w*y), 2*(y*z+w*x), 1-2*(x*x+y*y)], -1)], 1)

def expm(r):
    a = np.linalg.norm(r); K = np.array([[0, -r[2], r[1]], [r[2], 0, -r[0]], [-r[1], r[0], 0]])
    return np.eye(3)+K if a < 1e-9 else np.eye(3)+np.sin(a)/a*K+(1-np.cos(a))/a**2*K@K

def load(d, f):
    z = np.load(pathlib.Path(d)/'npz'/f'{f}.npz'); I, O = z['imu'], z['odom']; t = O[:, 1]-O[0, 1]; ti = I[:, 1]-O[0, 1]
    Rr = quat(O[:, 8:12]); R = np.einsum('ij,njk,kl->nil', T3, Rr, T3); v = np.einsum('ij,njk,nk->ni', T3, Rr, O[:, 5:8])
    p = np.stack([(O[:, 3]-O[0, 3])*111047., (O[:, 2]-O[0, 2])*111320*np.cos(np.radians(40.4657)), -(O[:, 4]-O[0, 4])], 1)
    g = lambda X: np.stack([np.interp(t, ti, X[:, i]) for i in range(3)], 1)
    return dict(t=t, p=p, v=v, R=R, f=g(I[:, 2:5]), w=g(I[:, 5:8]))

def usable(d):
    """airborne index range (height > HMIN), or None: under 90 s airborne, or a gap > 0.5 s"""
    a = np.flatnonzero(-d['p'][:, 2] > HMIN)
    if len(a) < 900 or (np.diff(d['t'][a[0]:a[-1]+1]) > 0.5).any(): return None
    return a[0], a[-1]

def drag_fit(d, m):
    """f_xy = -k (R'v)_xy + (R'[k w; 0])_xy + b, constant wind, least squares -> k, bx, by"""
    vb = np.einsum('nji,nj->ni', d['R'], d['v']); A = []; y = []
    for j in (0, 1):
        o = np.zeros((m.sum(), 2)); o[:, j] = 1; A.append(np.c_[-vb[m, j], d['R'][m, 0, j], d['R'][m, 1, j], o]); y.append(d['f'][m, j])
    x = np.linalg.lstsq(np.concatenate(A), np.concatenate(y), rcond=None)[0]; return x[0], x[3], x[4]

def air_vel(f, R, vD, k, b):
    """horizontal NED air velocity (vehicle minus wind) from the specific force, vertical wind = 0"""
    u = -(f[:, :2]-b)/k - R[:, 2, :2]*vD[:, None]
    return np.linalg.solve(R[:, :2, :2].transpose(0, 2, 1), u[..., None])[..., 0]

def law(w):
    tau = []; D = []; n = len(w)
    for L in LAG:
        if n-L < NPAIR: break
        d = w[L:]-w[:-L]; tau.append(L); D.append(max(np.mean(np.sum(d*d, 1))/4, 1e-9))
    tau = np.array(tau, float); D = np.array(D); best = None
    for T in TG:
        x, r = nnls(np.c_[1-np.exp(-tau/T), tau/2, np.ones(len(tau))]/D[:, None], np.ones(len(tau)))
        if best is None or r < best[0]: best = (r, np.sqrt(x[0]), T, np.sqrt(x[1]), np.sqrt(x[2]))
    return best[1:]

def predict(w, l, sn_min=0.05, sig_min=0.05):
    """Kalman filter of (mean random walk, Gauss-Markov gust) on the 1 Hz observed wind, then the integral of the held wind and its variance per axis"""
    sig, T, q, sn = l; sig = max(sig, sig_min); sn = max(sn, sn_min); a = np.exp(-1/T); P = np.diag([25., sig**2]); X = np.zeros((2, 2)); X[0] = w[0]
    F = np.diag([1, a]); Q = np.diag([q*q, sig**2*(1-a*a)]); h = np.ones(2)
    for z in w:
        X = F@X; P = F@P@F+Q; K = P@h/(h@P@h+sn**2); X = X+np.outer(K, z-h@X); P = P-np.outer(K, h@P)
    X = np.vstack([np.zeros(2), X]); P3 = np.zeros((3, 3)); P3[1:, 1:] = P; d = 0.1; a = np.exp(-d/T)
    F = np.array([[1, d, d], [0, 1, 0], [0, 0, a]]); Q = np.diag([0, q*q*d, sig**2*(1-a*a)]); out = {}
    for i in range(1, max(H)*10+1):
        X = F@X; P3 = F@P3@F.T+Q
        if i % 10 == 0 and i//10 in H: out[i//10] = (X[0].copy(), P3[0, 0])
    return out

def cut(d, i0, i1, il, k, b, laws):
    """one GNSS cut at sample il; everything the drone uses after il: accelerometer, gyro, vertical velocity"""
    t = d['t']; pre = slice(i0, il); wo = d['v'][pre, :2]-air_vel(d['f'][pre], d['R'][pre], d['v'][pre, 2], k, b)
    n = len(wo)//10; w1 = wo[len(wo)-n*10:].reshape(n, 10, 2).mean(1); own = law(w1); ie = min(i1, il+max(H)*10); g0 = d['w'][:30].mean(0)
    R = [d['R'][il]]
    for i in range(il, ie): R.append(R[-1]@expm(((d['w'][i]+d['w'][i+1])/2-g0)*(t[i+1]-t[i])))
    s = slice(il, ie+1); va = air_vel(d['f'][s], np.array(R), d['v'][s, 2], k, b)
    pa = np.vstack([np.zeros(2), np.cumsum((va[1:]+va[:-1])/2*np.diff(t[s])[:, None], 0)]); rows = []
    for nm, l in [('own', own)]+[(a, c if len(c) == 4 else (*c, own[3])) for a, c in laws]:
        pr = predict(w1, l)
        for h in H:
            j = h*10
            if il+j > ie: continue
            e = pa[j]+pr[h][0]*(t[il+j]-t[il])/h-(d['p'][il+j, :2]-d['p'][il, :2]); rows.append([nm, h, *e, pr[h][1], *l])
    sw = np.sqrt(np.mean(np.var(w1[-60:], 0))); return rows, sw, np.hypot(*w1[-60:].mean(0))

def table(d0, split, cal, laws):
    rows = []; skip = []
    for f in FL.index[(FL.split == split) & FL.route.str.startswith('R')]:
        if not (pathlib.Path(d0)/'npz'/f'{f}.npz').exists(): skip.append((int(f), 'no file')); continue
        d = load(d0, f); u = usable(d) if len(d['t']) > 100 else None
        if u is None: skip.append((int(f), 'short or gap')); continue
        k = cal['km']/(M0+FL.payload[f]/1000); b = np.array(cal['b'])
        for il in range(u[0]+PRE*10, u[1]-min(H)*10, STEP*10):
            r, sw, mw = cut(d, *u, il, k, b, laws); rows += [[f, FL.date[f], il, *x, sw, mw] for x in r]
    r = pd.DataFrame(rows, columns='flight date il m h eN eE V sig T q sn sw mw'.split()); r['err'] = np.hypot(r.eN, r.eE); r['nees'] = r.err**2/r.V/2
    print(split, 'flights used', r.flight.nunique(), 'days', r.date.nunique(), 'cuts', len(r[(r.m == 'own') & (r.h == H[0])]), 'skipped', skip); return r

def score(V, err): return -np.log(V)-err**2/V/2      # log density of the 2D error, constant dropped

def judge(r, cal, B=4000):
    out = {}; rng = np.random.default_rng(1); days = r.date.unique(); pick = [rng.integers(0, len(days), len(days)) for _ in range(B)]
    def boot(g, fn):
        ix = [np.flatnonzero(g.date.values == x) for x in days]; z = [fn(g.iloc[np.concatenate([ix[j] for j in p])]) for p in pick]; return np.nanpercentile(z, [5, 95])
    for h in H:
        g = {m: x.sort_values(['flight', 'il']).reset_index(drop=True) for m, x in r[r.h == h].groupby('m')}; o = g['own']; c = cal.get('scale', {}).get(str(h), {})
        print(f'h {h} s: cuts {len(o)}, flights {o.flight.nunique()}, days {o.date.nunique()}')
        for m, x in g.items():
            print(f'   {m:4s} err med {x.err.median():6.1f} p90 {x.err.quantile(.9):6.1f} m | own sigma med {np.sqrt(x.V).median():5.1f} | NEES med {x.nees.median():6.2f} mean {x.nees.mean():7.2f} | inside own 95 % {(x.nees < 2.996).mean():.2f} | log score {score(x.V, x.err).mean():.2f}')
        rho = lambda q: spearmanr(q.V, q.err)[0]; ci = boot(o, rho) if len(o) > 20 else (np.nan, np.nan)
        print(f'   P1 rho(own sigma, error) {rho(o):.2f} [{ci[0]:.2f}, {ci[1]:.2f}]; rivals: std of the wind {spearmanr(o.sw, o.err)[0]:.2f}, mean wind {spearmanr(o.mw, o.err)[0]:.2f}')
        out[h] = dict(rho=rho(o), rho_lo=ci[0], cov=(o.nees < 2.996).mean(), med=o.nees.median())
        x = o[['date']].copy(); x['d'] = score(o.V, o.err)-score(g['px4'].V, g['px4'].err); ci = boot(x, lambda q: q.d.mean()); out[h]['px4_lo'] = ci[0]
        print(f'   P3 log score own - px4 {x.d.mean():.2f} [{ci[0]:.2f}, {ci[1]:.2f}]')
        if c:
            for nm, Va, Ea, ca in (('dev law', g['dev'].V, g['dev'].err, c['dev']), ('std of the wind', o.sw**2, o.err, c['sw'])):
                x['d'] = score(o.V*c['own'], o.err)-score(Va*ca, Ea); ci = boot(x, lambda q: q.d.mean()); out[h][nm] = (x.d.mean(), *ci)
                print(f'   P4 log score own - {nm}, each with its dev scale: {x.d.mean():.2f} [{ci[0]:.2f}, {ci[1]:.2f}]')
    return out

if __name__ == '__main__':
    mode = sys.argv[1]
    if mode == 'cal':
        d0 = sys.argv[2]; C = []
        for f in FL.index[(FL.split == 'dev') & FL.route.str.startswith('R')]:
            if not (pathlib.Path(d0)/'npz'/f'{f}.npz').exists(): continue
            d = load(d0, f); u = usable(d)
            if u: m = np.zeros(len(d['t']), bool); m[u[0]:u[1]+1] = 1; k, bx, by = drag_fit(d, m); C.append([k*(M0+FL.payload[f]/1000), bx, by])
        md = np.median(C, 0); cal = dict(km=md[0], b=[md[1], md[2]], n=len(C)); o = table(d0, 'dev', cal, []); o = o[o.h == H[0]]
        cal['dev_law'] = [float(np.sqrt((o.sig**2).mean())), float(o['T'].median()), float(np.sqrt((o.q**2).mean())), float(np.sqrt((o.sn**2).mean()))]
        r = table(d0, 'dev', cal, [('dev', cal['dev_law'])]); cal['scale'] = {}
        for h in H:
            a = r[(r.h == h) & (r.m == 'own')]; b = r[(r.h == h) & (r.m == 'dev')]
            cal['scale'][str(h)] = dict(own=float(a.nees.mean()), dev=float(b.nees.mean()), sw=float((a.err**2/a.sw**2/2).mean()))
        json.dump(cal, open(sys.argv[3], 'w'), indent=1, default=float); print(json.dumps(cal, default=float))
    elif mode == 'run':
        cal = json.load(open(sys.argv[4])); r = table(sys.argv[2], sys.argv[3], cal, [('dev', cal['dev_law']), ('px4', PX4)]); r.to_csv(sys.argv[5], index=False)
    elif mode == 'judge':
        o = judge(pd.read_csv(sys.argv[2]), json.load(open(sys.argv[3])))[30]
        P = dict(P1=o['rho_lo'] > 0.2, P2=o['cov'] >= 0.80 and 0.35 <= o['med'] <= 1.40, P3=o['px4_lo'] > 0)
        print('RL-1 at 30 s:', ' '.join(f'{k} {"PASS" if v else "FAIL"}' for k, v in P.items()), '->', 'PASS' if all(P.values()) else 'FAIL')
        a = o['dev law']; print('P4 (reported, not gating):', 'own better' if a[1] > 0 else 'dev law better' if a[2] < 0 else 'not distinguishable')
