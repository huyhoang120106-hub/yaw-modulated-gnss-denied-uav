"""Bootstrap 95 % CIs (segments resampled, 2000 reps, seed 92905) of rho = median NEES / 1.386 for the Dryden
comparison (analysis 2), from per_segment.npz written by ws_ar_dryden.py."""
import os
import numpy as np
z = np.load(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'per_segment.npz'))
rows = z['rows']; pos = {r: i for i, r in enumerate(rows)}
dr = z['dry_rows']; ii = np.array([pos[r] for r in dr]); cls = z['cls'][ii]
rng = np.random.default_rng(92905)
TAUS = (30, 60, 120, 300)
print('Bootstrap 95 % CI of rho (2000 reps, seed 92905), Dryden sample; real vs D (V = |(5,0) - wbar|)')
for c in ('light', 'moderate', 'strong', 'all'):
    m = np.ones(len(ii), bool) if c == 'all' else cls == c
    n = int(m.sum())
    B = rng.integers(0, n, size=(2000, n))
    print('\n%s (n = %d)' % (c, n))
    for k in ('S1', 'S2', 'M'):
        for src, arr in (('real', z['nees_' + k][ii][m]), ('D', z['D_nees_' + k][m]), ('D0', z['D0_nees_' + k][m])):
            med = np.median(arr, axis=0)/1.386
            bs = np.median(arr[B], axis=1)/1.386
            lo, hi = np.percentile(bs, [2.5, 97.5], axis=0)
            print('  %-3s %-4s ' % (k, src) + ' '.join('%d s %.2f [%.2f, %.2f]' % (t, a, b, d) for t, a, b, d in zip(TAUS, med, lo, hi)))
        # paired: log NEES ratio real / D per segment is not meaningful (different winds); report CI of rho ratio
        a = z['nees_' + k][ii][m]; d = z['D_nees_' + k][m]
        r = np.median(a[B], axis=1)/np.median(d[B], axis=1)
        lo, hi = np.percentile(r, [2.5, 97.5], axis=0)
        print('  %-3s rho real / rho D: ' % k + ' '.join('%d s %.2f [%.2f, %.2f]' % (t, x, l, h) for t, x, l, h in
                                                      zip(TAUS, np.median(a, 0)/np.median(d, 0), lo, hi)))
# coverage of the 2-dof 95 % ellipse (chi2_2 0.95 = 5.991), all segments, for context
print('\nFraction of NEES > 5.991 (nominal 5 %%) at tau %s, Dryden sample:' % (TAUS,))
for k in ('S1', 'S2', 'M'):
    print('  %-3s real %s | D %s' % (k, ' '.join('%.3f' % x for x in np.mean(z['nees_' + k][ii] > 5.991, 0)),
                                    ' '.join('%.3f' % x for x in np.mean(z['D_nees_' + k] > 5.991, 0))))
