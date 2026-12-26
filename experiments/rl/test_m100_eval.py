"""Planted tests of m100_eval.py (no flight data needed). Run: python3 experiments/rl/test_m100_eval.py   (octave optional, section A)"""
import os, pathlib, shutil, subprocess, sys, tempfile
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent)); import m100_eval as M
import numpy as np, pandas as pd
bad = 0
def check(ok, s):
    global bad; bad += not ok; print('PASS' if ok else 'FAIL', s)
rng = np.random.default_rng(3); ROOT = pathlib.Path(__file__).resolve().parents[2]

def wind(n, sig, T, q, dt=0.1):
    a = np.exp(-dt/T); g = np.zeros((n, 2)); m = np.cumsum(rng.normal(0, q*np.sqrt(dt), (n, 2)), 0)+[3, -2.]; g[0] = rng.normal(0, sig, 2)
    e = rng.normal(0, sig*np.sqrt(1-a*a), (n, 2))
    for i in range(1, n): g[i] = a*g[i-1]+e[i]
    return m+g

def flight(n=1900, sig=1., T=6., q=.1, k=.2, b=(.1, -.03)):
    """a drone flying a triangle with tilt and yaw changes in a wind of known law; sensors exact"""
    t = np.arange(n)*.1; W = np.c_[wind(n, sig, T, q), np.zeros(n)]; yaw = np.cumsum(np.where((t % 40) < 4, .5, 0)*.1); roll = .1*np.sin(t/3); pit = .15*np.sin(t/5+1)
    w = np.c_[np.gradient(roll, .1), np.gradient(pit, .1), np.gradient(yaw, .1)]; w[:30] = 0; R = [np.eye(3)]
    for i in range(n-1): R.append(R[-1]@M.expm((w[i]+w[i+1])/2*.1))
    R = np.array(R); v = np.c_[4*np.cos(yaw), 4*np.sin(yaw), np.zeros(n)]; p = np.vstack([np.zeros(3), np.cumsum((v[1:]+v[:-1])/2*.1, 0)]); p[:, 2] = -50
    vb = np.einsum('nji,nj->ni', R, v-W); f = np.c_[-k*vb[:, :2]+b, np.full(n, -9.8)]; return dict(t=t, p=p, v=v, R=R, f=f, w=w), W

# A. the law fit equals estimator/e2_wind_law.m
W = wind(1500, 1., 6., .1)[::10]; l = M.law(W)
if shutil.which('octave'):
    with tempfile.TemporaryDirectory() as d:
        np.savetxt(d+'/w.txt', W, '%.17g')
        s = f"addpath('{ROOT}/estimator'); W=load('{d}/w.txt')'; g=struct('e2_lags',{list(M.LAG)},'e2_npair',{M.NPAIR},'sf_T',logspace(log10(0.5),log10(300),200)); l=e2_wind_law(0:size(W,2)-1,W,g); printf('%.12g %.12g %.12g %.12g\\n',l.sig,l.T,l.q,l.sn);"
        o = subprocess.run(['octave', '--no-gui', '-q', '--eval', s], capture_output=True, text=True, env={**os.environ, 'OMP_NUM_THREADS': '1'})
        try: z = np.array(o.stdout.split(), float); check(z.size == 4 and np.allclose(z, l, atol=1e-5, rtol=1e-5), f'A law = e2_wind_law.m {np.round(l, 4)} {np.round(z, 4)}')
        except ValueError: check(False, 'A octave '+o.stderr[:200])
else: print('SKIP A (no octave)')
# B. exact sensors: drag recovered; after the cut the error is only the wind's departure from the held wind
d, W = flight(sig=.0, q=0., T=5.); W[:] = 0
k, bx, by = M.drag_fit(d, np.ones(len(d['t']), bool)); check(abs(k-.2) < 1e-6 and abs(bx-.1) < 1e-6, f'B drag fit k {k:.4f} b {bx:.3f} {by:.3f}')
r, *_ = M.cut(d, 0, 1899, 700, .2, np.array([.1, -.03]), []); check(max(np.hypot(x[2], x[3]) for x in r) < .05, 'B constant wind, exact sensors: error < 5 cm at 60 s')
# C. no GNSS after the cut: corrupting the logged horizontal velocity and attitude after il changes nothing; corrupting the position changes only the score
d, _ = flight(); a = M.cut(d, 0, 1899, 700, .2, np.array([.1, -.03]), [('dev', (1, 5., .1, .1))])[0]; d2 = {x: y.copy() for x, y in d.items()}
d2['v'][701:, :2] += 50; d2['R'][701:] = np.eye(3); c = M.cut(d2, 0, 1899, 700, .2, np.array([.1, -.03]), [('dev', (1, 5., .1, .1))])[0]
check(all(np.allclose(x[1:], y[1:], atol=1e-9) for x, y in zip(a, c)), 'C post-cut velocity and attitude of the log are not used')
d2['f'][900:, 0] += .5; c = M.cut(d2, 0, 1899, 700, .2, np.array([.1, -.03]), [])[0]; check(abs(c[-1][2]-a[3][2]) > 1, 'C (control) a post-cut accelerometer change does change the result')
# D. honest when the law is known, and the judge sees an overconfident bound
z = []; dv = []
for i in range(60):
    d, _ = flight(sig=.4+1.6*(i % 6)/5, q=.03+.03*(i % 3)); r = M.cut(d, 0, 1899, 1200, .2, np.array([.1, -.03]), [('dev', (1.2, 6., .06, .1)), ('px4', M.PX4)])
    dv += [[i, f'day{i % 9}', 1200, *x, r[1], r[2]] for x in r[0]]
t = pd.DataFrame(dv, columns='flight date il m h eN eE V sig T q sn sw mw'.split()); t['err'] = np.hypot(t.eN, t.eE); t['nees'] = t.err**2/t.V/2
import io, contextlib
def J(x):
    with contextlib.redirect_stdout(io.StringIO()): return M.judge(x, {}, B=300)[30]
o = J(t); check(o['cov'] > .8 and .35 < o['med'] < 1.4 and o['rho'] > .2 and o['px4_lo'] > 0, f"D known-law winds: inside {o['cov']:.2f}, NEES med {o['med']:.2f}, rho {o['rho']:.2f}")
u = t.copy(); u.loc[u.m == 'own', 'V'] /= 9; u['nees'] = u.err**2/u.V/2; o = J(u); check(o['cov'] < .8, f"D (planted) sigma / 3: inside {o['cov']:.2f}, P2 fails")
u = t.copy(); q = u.m == 'own'; u.loc[q, 'V'] = rng.permutation(u.loc[q, 'V'].values); u['nees'] = u.err**2/u.V/2; o = J(u); check(o['rho_lo'] < .2, f"D (planted) shuffled sigma: rho {o['rho']:.2f}, P1 fails")
print('ALL PASS' if not bad else f'{bad} FAILED'); sys.exit(bad > 0)
