# Nafingalm dev files -> 2 Hz means of toward-east, toward-north, up, sonic temperature
import sys, glob, os, numpy as np, netCDF4
from concurrent.futures import ProcessPoolExecutor
S = sys.argv[1]
def one(f):
    d = netCDF4.Dataset(f); v = lambda k: np.ma.filled(d[k][:].astype(float), np.nan).ravel(); t = v('time'); X = np.array([v('u'), v('v'), v('w'), v('t_sonic')]); X[:, (np.abs(X[:3]) > 40).any(0) | (np.abs(X[3]) > 60)] = np.nan
    i = np.floor((t-t[0])*2).astype(int); ok = np.isfinite(X).all(0) & (i >= 0) & (i < 172800); n = 172800; c = np.bincount(i[ok], minlength=n); M = np.array([np.bincount(i[ok], weights=x[ok], minlength=n) for x in X])/np.maximum(c, 1); M[:, c == 0] = np.nan
    b = os.path.basename(f); np.savez_compressed(f'{S}/tw/out/naf_{b.split("_")[-1][:8]}.npz', x=M.astype('float32'), fs=2.0); return b[-17:-3], round(np.isnan(M[0]).mean(), 3), np.round(np.nanmean(M, 1), 2), {k: getattr(d[k], 'units', '') for k in ('u', 'v', 'w', 't_sonic')}
if __name__ == '__main__':
    with ProcessPoolExecutor(4) as e:
        for r in e.map(one, sorted(glob.glob(S+'/tw/naf/*.nc'))): print(*r)
