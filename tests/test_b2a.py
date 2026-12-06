"""T-B2a pipeline check (analysis/staged/B2a_criteria.md). Run: python3 tests/test_b2a.py"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'experiments', 'b2a'))
from b2a_lib import fit, holdout, dir_span, window_ok  # noqa: E402
from b2a_synth import make_log  # noqa: E402

GAIN_MIN = 0.05   # CHECK: D1 mixed threshold (criteria)


def pick(r):
    """Per-vehicle form choice of D1 from holdout RMSEs."""
    best_single = 'L' if r['L'] <= r['Q'] else 'Q'
    return 'LQ' if 1 - r['LQ']/min(r['L'], r['Q']) >= GAIN_MIN else best_single


rng = np.random.default_rng(92101)

# direction span helper
assert abs(dir_span(np.radians([0, 10, 350])) - np.radians(20)) < 1e-12
assert abs(dir_span(np.radians([0, 90, 180, 270])) - np.radians(270)) < 1e-12
W = make_log(rng, 'LQ', [0.3, 0.4], [0.02, 0.03], n_win=1)
n = W[0]['f'].shape[0]
assert window_ok(W[0], np.ones(n, bool), np.full(n, 3), np.zeros(n))[0]

# recovery: noise-free within 1 %, ICM noise within 10 %
for noise, tol in ((False, 0.01), (True, 0.10)):
    for _ in range(3):
        k1 = rng.uniform(0.2, 0.6, 2)
        k2 = rng.uniform(0.01, 0.05, 2)
        fr = fit('LQ', make_log(rng, 'LQ', k1, k2, noise=noise))
        est = np.array([fr['k'][0], fr['k'][1]])
        tru = np.array([[k1[0], k2[0]], [k1[1], k2[1]]])
        err = np.max(np.abs(est/tru - 1))
        print('recovery noise=%s: max rel err %.4f' % (noise, err))
        assert err < tol, err

# form selection: >= 9 of 10 synthetic vehicles per form
for form in ('L', 'Q', 'LQ'):
    hits = 0
    for _ in range(10):
        k1 = rng.uniform(0.2, 0.6, 2)
        k2 = rng.uniform(0.01, 0.05, 2)
        Wa = make_log(rng, form, k1, k2)
        Wb = make_log(rng, form, k1, k2)
        r = {m: holdout(m, Wa, Wb)[1] for m in ('L', 'Q', 'LQ')}
        hits += pick(r) == form
    print('form %s: %d / 10' % (form, hits))
    assert hits >= 9
print('test_b2a: pass')
