"""Reduced 2-D drag-aided Schmidt filter, built up toward the full E0 structure. The truth follows the filter's own
model exactly. States: p(2) v(2) th(2, tilt) ba(2) m(2, mean wind RW) g(2, gust GM) kd(2, consider) sa(2, accel
scale consider) be(2, GNSS GM error). Options switch parts on: gnss 'vel' / 'pos'; tilt states; bias state; sa.
Report the mean NEES of (mean wind), (bias), (velocity 30 s after the loss), for claims 1 % and 8 %."""
import numpy as np, sys
def rot(p): c, s = np.cos(p), np.sin(p); return np.array([[c, -s], [s, c]])
I2 = np.eye(2)
def run(sig_k, seed, gnss='vel', tilt=False, bias=False, sa=False, T_gnss=300.0, T_after=30.0):
    rng = np.random.default_rng(seed); dt = 0.02; n = int((T_gnss + T_after)/dt)
    g0 = 9.81; C = np.array([0.045, 0.035]); q = 0.1; sg = 0.9; Tg = 4.0; ag = np.exp(-dt/Tg)
    ra = 0.1; rp = 0.5; rv = 0.1; sbe = 1.5; tbe = 60.0; abe = np.exp(-dt/tbe); qt = 0.002; sa0 = 0.02/np.sqrt(3)
    N = 18; ix = dict(p=slice(0,2), v=slice(2,4), th=slice(4,6), ba=slice(6,8), m=slice(8,10), g=slice(10,12),
                      kd=slice(12,14), sa=slice(14,16), be=slice(16,18))
    def z(): return np.zeros(N)
    xt = z(); xt[2] = 5.0; xt[8:10] = [2.0, 14.0]; xt[12:14] = 1.0
    if bias: xt[6:8] = rng.normal(0, 0.45, 2)
    if sa: xt[14:16] = rng.normal(0, sa0, 2)
    if gnss == 'pos': xt[16:18] = rng.normal(0, sbe, 2)
    x = xt.copy(); x[6:8] = 0; x[14:16] = 0; x[16:18] = 0
    P0 = np.zeros(N); P0[0:2] = 1; P0[2:4] = 0.1; P0[4:6] = 1e-4 if tilt else 0; P0[6:8] = 0.45**2 if bias else 0
    P0[8:10] = 1; P0[10:12] = sg**2; P0[12:14] = sig_k**2; P0[14:16] = sa0**2 if sa else 0; P0[16:18] = sbe**2 if gnss == 'pos' else 0
    P = np.diag(P0)
    # truth errors drawn from the prior (so NEES is meaningful)
    x[0:4] = xt[0:4] + rng.normal(0, 1, 4)*np.sqrt(P0[0:4]); x[8:10] = xt[8:10] + rng.normal(0, 1, 2)
    xt[12:14] = 1 + rng.normal(0, sig_k, 2)
    Q = np.zeros(N); Q[2:4] = (0.02**2)*dt; Q[4:6] = qt**2*dt if tilt else 0; Q[8:10] = q**2*dt; Q[10:12] = sg**2*(1 - ag**2)
    Q[16:18] = sbe**2*(1 - abe**2) if gnss == 'pos' else 0; Q = np.diag(Q)
    keep = np.ones(N); keep[12:16] = 0
    for i in range(n):
        t = i*dt
        psi = (np.pi/2*np.sin(2*np.pi*2*t/60) if t < T_gnss else 0.0); R = rot(psi)
        acmd = 0.5*np.array([np.sin(2*np.pi*t/60), np.cos(2*np.pi*t/45)])
        # truth
        u = R.T@(xt[2:4] - xt[8:10] - xt[10:12]); nu = np.linalg.norm(u); fb = -(C*nu*u)*xt[12:14]
        th_t = xt[4:6]
        xt[0:2] += dt*xt[2:4]
        xt[2:4] += dt*(R@fb + acmd + (g0*th_t if tilt else 0)) + rng.normal(0, 0.02*np.sqrt(dt), 2)
        if tilt: xt[4:6] += rng.normal(0, qt*np.sqrt(dt), 2)
        xt[8:10] += rng.normal(0, q*np.sqrt(dt), 2); xt[10:12] = ag*xt[10:12] + rng.normal(0, sg*np.sqrt(1 - ag**2), 2)
        if gnss == 'pos': xt[16:18] = abe*xt[16:18] + rng.normal(0, sbe*np.sqrt(1 - abe**2), 2)
        # filter predict
        u = R.T@(x[2:4] - x[8:10] - x[10:12]); nu = np.linalg.norm(u) + 1e-9
        f0 = -(C*nu*u); fbk = f0*x[12:14]
        J = -np.diag(C)*nu - np.diag(C)@np.outer(u, u)/nu; A = np.diag(x[12:14])@J@R.T
        F = np.eye(N); F[0:2, 2:4] = dt*I2
        F[2:4, 2:4] += R@A*dt; F[2:4, 8:10] = -R@A*dt; F[2:4, 10:12] = -R@A*dt; F[2:4, 12:14] = R@np.diag(f0)*dt
        if tilt: F[2:4, 4:6] = g0*dt*I2
        F[10:12, 10:12] = ag*I2; F[16:18, 16:18] = abe*I2
        x[0:2] += dt*x[2:4]; x[2:4] += dt*(R@fbk + acmd + (g0*x[4:6] if tilt else 0)); x[10:12] *= ag; x[16:18] *= abe
        P = F@P@F.T + Q
        # accelerometer
        ut = R.T@(xt[2:4] - xt[8:10] - xt[10:12]); fbt = -(C*np.linalg.norm(ut)*ut)*xt[12:14]
        zacc = (1 + xt[14:16])*fbt + xt[6:8] + rng.normal(0, ra, 2)
        u = R.T@(x[2:4] - x[8:10] - x[10:12]); nu = np.linalg.norm(u) + 1e-9; f0 = -(C*nu*u); fbk = f0*x[12:14]
        J = -np.diag(C)*nu - np.diag(C)@np.outer(u, u)/nu; A = np.diag(x[12:14])@J@R.T
        H = np.zeros((2, N)); H[:, 2:4] = A; H[:, 8:10] = -A; H[:, 10:12] = -A; H[:, 12:14] = np.diag(f0)
        if bias: H[:, 6:8] = I2
        if sa: H[:, 14:16] = np.diag(fbk)
        h = fbk + (x[6:8] if bias else 0)
        S = H@P@H.T + ra**2*I2; K = (P@H.T@np.linalg.inv(S))*keep[:, None]
        x = x + K@(zacc - h); IKH = np.eye(N) - K@H; P = IKH@P@IKH.T + K@K.T*ra**2
        if t < T_gnss and i % 10 == 0:
            if gnss == 'vel':
                H = np.zeros((2, N)); H[:, 2:4] = I2; zz = xt[2:4] + rng.normal(0, rv, 2); hh = x[2:4]; Rm = rv**2
            else:
                H = np.zeros((2, N)); H[:, 0:2] = I2; H[:, 16:18] = I2; zz = xt[0:2] + xt[16:18] + rng.normal(0, rp, 2); hh = x[0:2] + x[16:18]; Rm = rp**2
            S = H@P@H.T + Rm*I2; K = (P@H.T@np.linalg.inv(S))*keep[:, None]
            x = x + K@(zz - hh); IKH = np.eye(N) - K@H; P = IKH@P@IKH.T + K@K.T*Rm
        if abs(t - T_gnss) < dt/2:
            em = x[8:10] - xt[8:10]; nm = em@np.linalg.solve(P[8:10, 8:10], em)
            nb = np.nan
            if bias:
                eb = x[6:8] - xt[6:8]; nb = eb@np.linalg.solve(P[6:8, 6:8], eb)
    e = x[2:4] - xt[2:4]
    return nm, nb, e@np.linalg.solve(P[2:4, 2:4], e)
cfgs = [dict(gnss='vel'), dict(gnss='pos'), dict(gnss='pos', tilt=True), dict(gnss='pos', tilt=True, bias=True),
        dict(gnss='pos', tilt=True, bias=True, sa=True)]
for cfg in cfgs:
    for sig in (0.01, 0.08):
        r = np.array([run(sig, s, **cfg) for s in range(8)])
        print(f'{str(cfg):60s} claim {sig:.2f}: NEES mean wind {r[:,0].mean():7.2f} | bias {np.nanmean(r[:,1]) if cfg.get("bias") else float("nan"):7.2f} | velocity 30 s after {r[:,2].mean():7.2f}  (expected ~2 each)', flush=True)
