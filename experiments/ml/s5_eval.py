"""Stage S5 / S6 evaluator: the checks of analysis/staged/env/S5_criteria.md (5f pilot and 5g smoke) and of S6_criteria.md Sections 2-3
(tag s6: 60 segments x 10 flyers, with check A on the akf3 settings), exactly as written there. The flyer set depends on the tag:
5f / 5g the eight flyers of S5, s6 those plus iaer100 and iaert100 (the IAE window N = 100, Mohamed & Schwarz 1999).

Usage: python3 s5_eval.py <tag_flights.csv> <tag_features.csv> [<2D lh_features_rn.csv>] [--tests-green]

Inputs (written by checks/s5_check.m on the run's summary job):
  <tag>_flights.csv   one row per EXPECTED (seed, flyer): file, mission, calibration, law, filter settings (S5_criteria Section 5 item 6)
  <tag>_features.csv  P3N_EXPORT with dref 'entry': one row per entered flight (L20, L50, cen20, cen50, alt_err, law_v_*, dg20_<I_C1>, ...)
  2D table            results/env/pre/lh_features_rn.csv of run 47549788985 (150 rows, dref 1), needed by P (5g gate, 5f logged)
  --tests-green       C4a / C4b are decided by the workflow `tests` on the run's commit (MATLAB R2022b and Octave); the flag says they
                      passed. Without it they are NOT EVALUATED here and the verdict is INCOMPLETE, never PASS.

Every threshold below is a CHECK constant copied from S5_criteria.md; none is changed after a 3D number is seen. S5 compares no flyer
with another: each flyer is checked only against its own configuration, its own logs and its own 2D twin. Exit code 0 PASS, 1 FAIL,
2 INCOMPLETE. On a FAIL: STOP (S5_criteria.md): hypotheses only, no fix, no re-run.
"""
import sys

import numpy as np
import pandas as pd

# ---- the flyers (S5_criteria.md Sections 1-3) ----
FLYERS = ('e2cm', 'e0cm', 'iaer', 'iaert', 'vb', 'vbt', 'e0p', 'e0p_def')  # SOURCE: config/p3n_flyers.m, S5_criteria Section 1 (tags s5f, s5g)
CALIBRATING = ('e2cm', 'e0cm', 'iaer', 'iaert', 'vb', 'vbt', 'e0p')        # C2: e0p calibrates once E0P_spec Q-2 is in
NO_CAL = ('e0p_def',)                                                       # C2: env.e1cal empty on every flight
NO_LAW = ('iaer', 'iaert', 'vb', 'vbt', 'e0p', 'e0p_def')                   # C3c: env.e2law empty
NEW_IAE = ('iaer100', 'iaert100')                                           # S6 Section 1 (W1): IAE-R with N = 100 epochs / 100 s, batch-calibrated like iaer / iaert, no law
FLYERS_S6 = FLYERS[:4] + NEW_IAE + FLYERS[4:]                               # S6_criteria Section 1: the 10 real flyers
CALIBRATING_S6 = CALIBRATING[:4] + NEW_IAE + CALIBRATING[4:]                # S6 C2: iaer100 / iaert100 calibrate as iaer / iaert (batch)
NO_LAW_S6 = NO_LAW[:2] + NEW_IAE + NO_LAW[2:]                               # S6 C3: competitors have no law
AKF_FLYERS = ('iaer', 'iaert', 'iaer100', 'iaert100', 'vb', 'vbt')          # S6 check A: the flyers of kind akf3
TWINS = ('e2cm', 'e0cm', 'iaer', 'iaert', 'vb', 'vbt')                      # P: the flyers with a 2D twin
NO_TWIN = ('e0p', 'e0p_def')                                                # P: ratio logged against the 2D e0p, never banded
EXPECTED_SEEDS = {'s5f': 3, 's5g': 15, 's6': 60}                           # S5 Section 1 / S6 Section 2: segments per run (flights = seeds x flyers)


def flyers_for(tag):
    return FLYERS_S6 if tag == 's6' else FLYERS


def calibrating_for(tag):
    return CALIBRATING_S6 if tag == 's6' else CALIBRATING


def no_law_for(tag):
    return NO_LAW_S6 if tag == 's6' else NO_LAW


# ---- thresholds, fixed before any 3D flight (S5_criteria.md Section 3) ----
N_MIN_CAL = 100            # CHECK C2a: fixes in the calibration window (e1g_params.m:15)
CAL_OK_5G_MIN = 14         # CHECK C2b: flights with cal.ok per calibrating flyer in 5g (of 15)
REL_TOL = 1e-12            # CHECK C2c, C3a, C3b, V: relative equality of two logged values
MOVE_TOL = 1e-6            # CHECK C3a: at least one of the three settings differs from its build value by more than this (relative)
N_LOOPS = 4                # CHECK C5: figure-eight loops of every flight
E_FIRST_MEDIAN_MAX = 3.0   # CHECK C5: [m] median horizontal error at the first loss over all flights
ALT_ERR_MAX = 12.5         # CHECK V: [m] the whole barometer bias range, +-150 Pa / (1.225 kg/m3 x 9.81 m/s2) = 12.48 m (p3_params.m:117-119)
CF3 = np.round(np.arange(1, 41) * 0.1, 1)   # CHECK: scales of the 3D export, as config/p3n_export_params.m CF = 0.1:0.1:4 (the CSV does not store the grid)
I_C1 = int(np.where(CF3 == 1.0)[0][0]) + 1   # 1-based column index of c = 1 (10)
WALL_MAX = 3600.0          # CHECK W: [s] per flight on GitHub MATLAB
NONENTRY_5G_COMP_MAX = 2   # CHECK C1c: non-entries over the competitors and e0p / e0p_def flights (90) in 5g
PORT_LO, PORT_HI = 1 / 3, 3.0   # CHECK P: band of the per-flyer median L*_3D / L*_2D at W 20
PORT_MIN_PAIRED = 13       # CHECK P: segments paired per flyer in 5g (of 15)
OWN_DANGER_REF = 0.10      # N: RN revision 12 reference for e2cm's W 20 danger, written next to the number, no PASS / FAIL
NONENTRY_S6_COMP_MAX = 6   # CHECK S6 C1c: non-entries over the other 8 flyers (480 flights); GIẢ THUYẾT Poisson 2.3, P(>= 7) = 0.9 % (S6_criteria Section 3)
CAL_OK_S6_MIN = 56         # CHECK S6 C2: flights with cal.ok per calibrating flyer (of 60), the 93 % of S5's 14 of 15
ENVELOPE_FLYERS = 4        # CHECK S6 C1 envelope rule: failures all on one seed and at least this many flyers fail there -> STOP
# S6 check A (S6_criteria Section 3): the published settings, copied from experiments/p2/akf_params.m (SOURCE tags there), none changed
AKF_IAE_N, AKF_IAE_T = 20, 20.0            # [epochs], [s] Mohamed diss. Calgary 1999, Sec. 5.2.3 / 5.2.6 (akf_params.m:7,11)
AKF_IAE_N100, AKF_IAE_T100 = 100, 100.0    # [epochs], [s] Mohamed & Schwarz, J. Geodesy 73 (1999) p. 200: the journal setting N = 100 (decisions.md 2026-12-13)
AKF_VB_RHO = 1 - np.exp(-4)                # [-] Sarkka & Nummenmaa, IEEE TAC 54 (2009), Sec. III (akf_params.m:13)
AKF_VB_DT_SRC = 0.1                        # [s] same (akf_params.m:14)
AKF_VB_N_ITER, AKF_VB_ALPHA0 = 2, 1        # [-] same (akf_params.m:15-16)
AKF_RHO_TOL = 1e-12                        # CHECK: relative equality of a logged rho with its formula
JOBS = 40                  # W: concurrent jobs of the sizing GIẢ THUYẾT (GitHub Pro)

PASS, FAIL, LOGGED, NOT_EVAL = 'PASS', 'FAIL', 'LOGGED', 'NOT EVALUATED'


def _num(s):
    return pd.to_numeric(s, errors='coerce')


def _rel_ok(s, tol=REL_TOL):
    """A column that must be finite and <= tol; NaN fails."""
    v = _num(s)
    return v.notna() & (v <= tol)


def _list(df, cols=('flyer', 'seed')):
    return '; '.join('/'.join(str(r[c]) for c in cols) for _, r in df.iterrows())


class Report:
    def __init__(self):
        self.rows = []

    def add(self, cid, status, text, required=True):
        self.rows.append((cid, status, text, required))

    def get(self, cid):
        return [r for r in self.rows if r[0] == cid][0]

    def verdict(self):
        req = [r for r in self.rows if r[3]]
        if any(r[1] == FAIL for r in req):
            return FAIL
        if any(r[1] == NOT_EVAL for r in req):
            return 'INCOMPLETE'
        return PASS

    def show(self, log=print):
        for cid, st, text, req in self.rows:
            log(f'{st:>14}  {cid:<6} {text}')
        log(f'VERDICT {self.verdict()}')


def _akf_expected(f, dt, be, ge):
    """The settings AKF3_SETTINGS (estimator/akf3_settings.m) gives flyer f at filter step dt, with the baro / GNSS steps be, ge (in dt).
    iaer / iaert / vb / vbt: the published 20 epochs / 20 s, rho = 1 - e^-4, 2 iterations, alpha0 1; iaer100 / iaert100: the window 100 epochs / 100 s
    (nothing else differs from iaer / iaert: the memory scale does not enter rho of an IAE flyer). Returns (N (3), rho (3), n_iter, alpha0, N_used (3))."""
    secs = f in ('iaert', 'iaert100', 'vbt')                                 # iaert, iaert100, vbt: the same memory read in seconds
    n_ep, t_s = (AKF_IAE_N100, AKF_IAE_T100) if f in NEW_IAE else (AKF_IAE_N, AKF_IAE_T)
    steps = np.array([dt, be * dt, ge * dt])                  # accelerometer, baro and GNSS group steps [s]
    if secs:
        n = np.floor(t_s / steps + 0.5)                       # round half up, as MATLAB round for positive numbers
        rho = AKF_VB_RHO ** (steps / AKF_VB_DT_SRC)
    else:
        n = np.full(3, float(n_ep))
        rho = np.full(3, AKF_VB_RHO)
    n_used = n.copy() if f.startswith('iae') else np.full(3, np.nan)   # the window of the built IAE state (NaN for VB: no window)
    return n, rho, AKF_VB_N_ITER, AKF_VB_ALPHA0, n_used


def _check_a(R):
    """S6_criteria Section 3 check A on the flights table R (rows with a readable file). Returns (status, text)."""
    bad, nrows = [], 0
    for f in AKF_FLYERS:
        x = R[R.flyer == f]
        if len(x) == 0:
            bad.append(f'{f}: no flight')
            continue
        for _, r in x.iterrows():
            nrows += 1
            dt, be, ge = (_f(r.get('akf_dt')), _f(r.get('akf_baro_every')), _f(r.get('akf_gnss_every')))
            if not (np.isfinite([dt, be, ge]).all() and dt > 0 and be >= 1 and ge >= 1):
                bad.append(f'{f}/{int(r.seed)}: step not logged')
                continue
            n, rho, n_iter, alpha0, n_used = _akf_expected(f, dt, be, ge)
            got_n = np.array([_f(r.get(c)) for c in ('akf_N_am', 'akf_N_b', 'akf_N_g')])
            got_rho = np.array([_f(r.get(c)) for c in ('akf_rho_am', 'akf_rho_b', 'akf_rho_g')])
            got_u = np.array([_f(r.get(c)) for c in ('akf_Nu_am', 'akf_Nu_b', 'akf_Nu_g')])
            why = []
            if not (np.isfinite(got_n).all() and (got_n == n).all()):
                why.append(f'N {got_n.tolist()} want {n.tolist()}')
            if not (np.isfinite(got_rho).all() and (np.abs(got_rho - rho) <= AKF_RHO_TOL * np.abs(rho)).all()):
                why.append(f'rho {got_rho.tolist()} want {rho.tolist()}')
            if not (_f(r.get('akf_n_iter')) == n_iter and _f(r.get('akf_alpha0')) == alpha0):
                why.append(f'n_iter / alpha0 {_f(r.get("akf_n_iter"))} / {_f(r.get("akf_alpha0"))} want {n_iter} / {alpha0}')
            if not ((np.isnan(got_u) == np.isnan(n_used)).all() and (got_u[~np.isnan(n_used)] == n_used[~np.isnan(n_used)]).all()):
                why.append(f'window in the built state {got_u.tolist()} want {n_used.tolist()}')
            if why:
                bad.append(f'{f}/{int(r.seed)}: ' + ', '.join(why))
    txt = (f'settings logged at build equal the published ones on {nrows - len([b for b in bad if "/" in b.split(":")[0]])} of {nrows} akf3 flights '
           f'(iaer100 N = {AKF_IAE_N100} epochs, iaert100 N = round({AKF_IAE_T100:g} s / step) per group, iaer / iaert / vb / vbt unchanged, '
           f'the other fields equal to iaer / iaert)')
    if bad:
        txt += ' -> ' + '; '.join(bad[:12]) + (f'; and {len(bad) - 12} more' if len(bad) > 12 else '')
    return (PASS if not bad else FAIL), txt


def _f(v):
    """A table cell as float, NaN when absent or not a number."""
    try:
        return float(v)
    except (TypeError, ValueError):
        return float('nan')


def evaluate(fl, ft, r2d=None, tests_green=False, log=print):
    """fl flights table, ft features table, r2d the 2D lh_features_rn table or None. Returns the Report."""
    rep = Report()          # a check with no flight to read (an empty set) is a FAIL, not a vacuous PASS
    tag = str(fl['tag'].iloc[0])
    assert tag in EXPECTED_SEEDS, f'unknown tag {tag}'
    g5 = tag == 's5g'
    s6 = tag == 's6'
    strict = g5 or s6              # the tags with the C1c / C1d / C2b form of a many-segment run
    FLY, CAL, NOLAW = flyers_for(tag), calibrating_for(tag), no_law_for(tag)
    fl = fl.copy()
    for c in fl.columns:
        if c not in ('tag', 'flyer', 'nonentry_class', 'last_event', 'mode', 'commit'):
            fl[c] = _num(fl[c])
    for c in ('nonentry_class', 'last_event', 'mode', 'commit'):
        fl[c] = fl[c].fillna('').astype(str)
    ft = ft.copy()

    # ---- C0 the table is the expected set (guard on the evaluator's input, not a criterion) ----
    nexp = EXPECTED_SEEDS[tag] * len(FLY)
    ok_set = (len(fl) == nexp and set(fl['flyer']) == set(FLY) and
              fl.groupby('flyer').size().eq(EXPECTED_SEEDS[tag]).all() and not fl.duplicated(['seed', 'flyer']).any())
    rep.add('C0', PASS if ok_set else FAIL, f'{len(fl)} rows for {nexp} expected flights ({EXPECTED_SEEDS[tag]} segments x {len(FLY)} flyers)')

    have = (fl.exists == 1) & (fl.readable == 1)
    R = fl[have]
    # ---- C1 every flight completes, non-entry as in 2D RN ----
    bad_file = fl[~have | (fl.log_finite != 1)]
    unknown = fl[have & (fl.entered != 1) & (fl.nonentry_class == 'unknown')]       # C1d: counts as a failed flight
    nfail = len(bad_file[~bad_file.index.isin(unknown.index)]) + len(unknown)
    rep.add('C1a', PASS if nfail == 0 else FAIL, f'failed flights {nfail} (no file / unreadable / non-finite 1 Hz log: {len(bad_file)}; '
            f'non-entry of unknown class (C1d): {len(unknown)}); resume count and job: chưa có số (not in the files)'
            + ('' if nfail == 0 else ' -> ' + _list(pd.concat([bad_file, unknown]).drop_duplicates())))
    non = R[R.entered != 1]
    cls = non.nonentry_class.value_counts().to_dict()
    lst = '; '.join(f'{r.flyer}/{int(r.seed)} {r.nonentry_class} (last event {r.last_event or "none"})' for r in non.itertuples())
    if not strict:
        rep.add('C1b', PASS if len(non) == 0 else FAIL, f'5f: {len(non)} non-entering flights (any -> STOP) {cls} {lst}')
    else:
        a = non[non.flyer.isin(('e2cm', 'e0cm'))]
        b = non[~non.flyer.isin(('e2cm', 'e0cm'))]
        lim_b = NONENTRY_S6_COMP_MAX if s6 else NONENTRY_5G_COMP_MAX
        n_b = EXPECTED_SEEDS[tag] * (len(FLY) - 2)
        okc = len(a) == 0 and len(b) <= lim_b
        rep.add('C1c', PASS if okc else FAIL, f'{tag}: e2cm / e0cm non-entries {len(a)} (limit 0), the other {len(FLY) - 2} flyers {len(b)} '
                f'of {n_b} (limit {lim_b}); {cls} {lst}')
    rep.add('C1d', PASS if len(unknown) == 0 else FAIL, f'non-entering flights whose class cannot be read: {len(unknown)}',
            required=strict)
    if s6:
        # envelope rule (S6_criteria Section 3 C1, because of 5g L20): failures (no / unreadable / non-finite file, non-entry) all on one seed
        # and >= 4 flyers failing there -> STOP, the seed and its frac_sat listed; excluding such a seed is a user decision (Q4), not applied here
        fails = pd.concat([bad_file, non]).drop_duplicates(['seed', 'flyer'])
        env_hit = len(fails) > 0 and fails['seed'].nunique() == 1 and fails['flyer'].nunique() >= ENVELOPE_FLYERS
        if env_hit:
            sd_ = int(fails['seed'].iloc[0])
            sat = fl[fl.seed == sd_].frac_sat.round(3).tolist()
            txt = (f'STOP: all {len(fails)} failed flights sit on seed {sd_} and {fails["flyer"].nunique()} flyers fail there ({_list(fails)}); '
                   f'frac_sat of that seed {sat}; sigma_u: chưa có số (not in the flights table, read data/s3_segments.csv); exclusion is a user decision (Q4)')
        else:
            txt = f'no seed on which >= {ENVELOPE_FLYERS} flyers fail and all failures sit ({len(fails)} failed flights)'
        rep.add('C1e', FAIL if env_hit else PASS, txt)
    E = R[R.entered == 1]

    # ---- C2 calibration at mission length ----
    cal = E[E.flyer.isin(CAL)]
    a_ok = (cal.t_cal_end.notna() & np.isfinite(cal.t_cal_end) & (cal.t_runup < cal.t_cal_end) & (cal.t_cal_end < cal.t_entry) &
            (cal.cal_n >= N_MIN_CAL))
    rep.add('C2a', PASS if a_ok.all() and len(cal) else FAIL, f'window filled: {int(a_ok.sum())} of {len(cal)} calibrating flights have '
            f't_runup < t_cal_end < t_entry and n >= {N_MIN_CAL}' + ('' if a_ok.all() else ' -> ' + _list(cal[~a_ok])))
    okf = cal.cal_ok == 1
    if not strict:
        rep.add('C2b', PASS if okf.all() and len(cal) else FAIL, f'5f fit ok on {int(okf.sum())} of {len(cal)} calibrating flights'
                + ('' if okf.all() else ' (cause: the fit returns too few fixes or a non-physical coefficient) -> ' + _list(cal[~okf])))
    else:
        cnt = {f: int((cal[cal.flyer == f].cal_ok == 1).sum()) for f in CAL}
        need = CAL_OK_S6_MIN if s6 else CAL_OK_5G_MIN
        okb = all(v >= need for v in cnt.values())
        rep.add('C2b', PASS if okb else FAIL, f'{tag} fit ok per flyer (need >= {need} of {EXPECTED_SEEDS[tag]}): {cnt}'
                + ('' if okb else ' -> ' + _list(cal[~okf])))
    ok1 = cal[cal.cal_ok == 1]
    c_ok = _rel_ok(ok1.dm_err)
    rep.add('C2c', PASS if c_ok.all() and len(ok1) else FAIL, f'drag model at the entry equals the calibrated one (rel <= {REL_TOL:g}): '
            f'{int(c_ok.sum())} of {len(ok1)} flights with ok = 1, worst {ok1.dm_err.max():.3g}'
            + ('' if c_ok.all() else ' -> ' + _list(ok1[~c_ok])))
    nc = E[E.flyer.isin(NO_CAL)]
    rep.add('C2d', PASS if (nc.cal_present == 0).all() and len(nc) else FAIL, f'e0p_def: env.e1cal empty on {int((nc.cal_present == 0).sum())} of {len(nc)} flights')

    # ---- C3 E2 updates em in flight (e2cm); e0cm stays nominal ----
    e2 = E[E.flyer == 'e2cm']
    c3a = (e2.law_present == 1) & e2.law_sig.gt(0) & e2.law_T.gt(0) & e2.law_q.ge(0) & e2.n_law_app.ge(1) & _rel_ok(e2.c3a_err) & e2.c3_move.gt(MOVE_TOL)
    rep.add('C3a', PASS if c3a.all() and len(e2) else FAIL, f'e2cm: law finite and positive, >= 1 update applied, em = law with floors (rel <= {REL_TOL:g}), '
            f'moved from build > {MOVE_TOL:g}: {int(c3a.sum())} of {len(e2)}; worst c3a_err {e2.c3a_err.max():.3g}, '
            f'min move {e2.c3_move.min():.3g}, updates applied {int(e2.n_law_app.min()) if len(e2) and e2.n_law_app.notna().all() else "NaN"}..'
            + ('' if c3a.all() else ' -> ' + _list(e2[~c3a])))
    e0 = E[E.flyer == 'e0cm']
    c3b = (e0.law_present == 1) & e0.law_sig.notna() & e0.law_T.notna() & e0.law_q.notna() & _rel_ok(e0.c3_move)
    rep.add('C3b', PASS if c3b.all() and len(e0) else FAIL, f'e0cm: law finite, em equals the build values (rel <= {REL_TOL:g}): {int(c3b.sum())} of {len(e0)}; '
            f'worst {e0.c3_move.max():.3g}' + ('' if c3b.all() else ' -> ' + _list(e0[~c3b])))
    nl = E[E.flyer.isin(NOLAW)]
    rep.add('C3c', PASS if (nl.law_present == 0).all() and len(nl) else FAIL, f'competitors, e0p, e0p_def: env.e2law empty on {int((nl.law_present == 0).sum())} of {len(nl)}')

    # ---- C4 truth isolation ----
    if tests_green:
        rep.add('C4a', PASS, 'static grep tests (test_e3x_isolation, test_p3n_log 5) green on the run commit, as stated by --tests-green')
        rep.add('C4b', PASS, 'estimator-never-receives-n3 tests green on the run commit, as stated by --tests-green')
    else:
        rep.add('C4a', NOT_EVAL, 'decided by workflow `tests` on the run commit (MATLAB R2022b and Octave); pass --tests-green once seen')
        rep.add('C4b', NOT_EVAL, 'decided by workflow `tests` on the run commit; pass --tests-green once seen')
    c4c = have & (fl['mode'] == 'flyer') & (fl.cfg_sim_n == 0)
    rep.add('C4c', PASS if c4c[have].all() and have.any() else FAIL, f'r.params.mode = flyer and cfg.sim empty on {int(c4c[have].sum())} of {int(have.sum())} flights'
            + ('' if c4c[have].all() else ' -> ' + _list(fl[have & ~c4c])))

    # ---- C5 sanity ----
    ef = R.e_first.dropna()
    med = float(ef.median()) if len(ef) else float('nan')
    rep.add('C5a', PASS if len(ef) and med <= E_FIRST_MEDIAN_MAX else FAIL, f'median horizontal error at the first loss {med:.3g} m over {len(ef)} flights (<= {E_FIRST_MEDIAN_MAX:g})')
    chain = ['t_loss', 't_det', 't_regain', 't_f8', 't_runup', 't_entry']
    inc = pd.Series(True, index=E.index)
    for u, v in zip(chain[:-1], chain[1:]):
        # L24 (user 2026-12-14, after S6): a loss on a GNSS epoch is detected at that epoch, so t_loss <= t_det; every other pair strict
        inc &= E[u].notna() & E[v].notna() & ((E[u] <= E[v]) if (u, v) == ('t_loss', 't_det') else (E[u] < E[v]))
    back = (E.fallback == 1) | (E.t_back.notna() & (E.t_regain < E.t_back) & (E.t_back < E.t_f8))
    loops = E.n_loops == N_LOOPS
    ev_ok = inc & back & loops
    rep.add('C5b', PASS if ev_ok.all() and len(E) else FAIL, f'events increasing t_loss <= t_det, then strictly {" < ".join(chain[1:])}, t_back between t_regain and t_f8 without fallback, '
            f'n_loops = {N_LOOPS}: {int(ev_ok.sum())} of {len(E)} entered flights' + ('' if ev_ok.all() else ' -> ' + _list(E[~ev_ok])))
    fx = ft.copy()
    for c in fx.columns:
        if c not in ('flyer', 'cls', 'vib'):
            fx[c] = _num(fx[c])
    key = fx[['seed', 'flyer']].apply(tuple, axis=1) if len(fx) else pd.Series([], dtype=object)
    have_row = E[['seed', 'flyer']].apply(tuple, axis=1).isin(set(key)) if len(E) else pd.Series([], dtype=bool)
    rows_ok = (fx.L20 > 0) & (fx.L50 > 0) & (fx.cen20 == 0) & (fx.cen50 == 0)
    c5c = have_row.all() and rows_ok.all() and len(fx) > 0
    rep.add('C5c', PASS if c5c else FAIL, f'export rows: {len(fx)} for {len(E)} entered flights (a missing row counts as a fault), L20, L50 > 0 and '
            f'cen20 = cen50 = 0 on {int(rows_ok.sum())}; censored rows: {int(((fx.cen20 != 0) | (fx.cen50 != 0)).sum())}'
            + ('' if c5c else ' -> missing ' + _list(E[~have_row]) + ' bad ' + _list(fx[~rows_ok])))
    rep.add('C5l', LOGGED, f'error at the entry median {E.e_entry.median():.3g} m (max {E.e_entry.max():.3g}); frac_sat median {R.frac_sat.median():.3g}, '
            f'frac_clamp median {R.frac_clamp.median():.3g}, max tilt {R.tilt_max.max():.3g} rad', required=False)

    # ---- V vertical: horizontal law only, reading (A) ----
    ev = E[E.flyer.isin(('e2cm', 'e0cm'))]
    v1 = _rel_ok(ev.v_err)
    rep.add('V1', PASS if v1.all() and len(ev) else FAIL, f'(A) e2cm / e0cm: sig_v, tau_v at the entry equal the build values (rel <= {REL_TOL:g}): {int(v1.sum())} of {len(ev)}'
            + ('' if v1.all() else ' -> ' + _list(ev[~v1])))
    e3 = E[E.em_q_wz.notna()]
    v2 = (e3.em_q_wz == 0) & (e3.em_P39 == 0)
    rep.add('V2', PASS if v2.all() and len(e3) else FAIL, f'state 39 inert (q_wz = 0, P(39, 39) = 0) on {int(v2.sum())} of {len(e3)} flights with the e3x filter'
            + ('' if v2.all() else ' -> ' + _list(e3[~v2])))
    lv = fx[['law_v_sig', 'law_v_T', 'law_v_q']]
    rep.add('V3', PASS if lv.isna().all().all() and len(fx) else FAIL, f'law_v_sig, law_v_T, law_v_q NaN on {int(lv.isna().all(axis=1).sum())} of {len(fx)} export rows')
    ae = fx.alt_err
    v4 = ae.notna() & (ae <= ALT_ERR_MAX)
    rep.add('V4', PASS if v4.all() and len(fx) else FAIL, f'alt_err <= {ALT_ERR_MAX:g} m on {int(v4.sum())} of {len(fx)} entered flights, max {ae.max():.3g} m'
            + ('' if v4.all() else ' -> ' + _list(fx[~v4])))

    # ---- W wall time ----
    w = R.wall
    wok = w.notna() & (w <= WALL_MAX)
    per = ', '.join(f'{f} {R[R.flyer == f].wall.median():.0f}/{R[R.flyer == f].wall.quantile(.95):.0f}/{R[R.flyer == f].wall.max():.0f}' for f in FLY if (R.flyer == f).any())
    med_w = float(w.median()) if w.notna().any() else float('nan')
    rep.add('W', PASS if wok.all() and len(R) else FAIL, f'wall per flight <= {WALL_MAX:g} s on {int(wok.sum())} of {len(R)}; median/p95/max s per flyer: {per}; total {w.sum() / 3600:.2f} flight hours; '
            f'GIẢ THUYẾT sizing: {1000 * med_w / 3600 / JOBS:.2f} h of wall per 1000 flights on {JOBS} jobs = 1000 x median {med_w:.0f} s / 3600 / {JOBS} (S6 sets the S7 / S8 sizes)'
            + ('' if wok.all() else ' -> ' + _list(R[~wok])))

    # ---- P 2D -> 3D port band (5g gate; 5f logs it) ----
    port = {}
    pstat, ptext = (NOT_EVAL, 'no 2D table given (python3 s5_eval.py <flights> <features> <lh_features_rn.csv>)')
    if r2d is not None:
        d2 = r2d.copy()
        dref_ok = (_num(d2['dref']) == 1).all() and (_num(fx['dref']) == 1).all() if len(fx) else False
        parts, fails = [], []
        for f in TWINS + NO_TWIN:
            twin = 'e0p' if f in NO_TWIN else f
            a = fx[fx.flyer == f].set_index('seed')
            b = d2[d2.flyer == twin].set_index('seed')
            seeds = sorted(set(a.index) & set(b.index))
            out = {}
            for W in (20, 50):
                la = _num(a.loc[seeds, f'L{W}']) if seeds else pd.Series(dtype=float)
                lb = _num(b.loc[seeds, f'L{W}']) if seeds else pd.Series(dtype=float)
                ok = (la > 0) & (lb > 0)
                out[W] = float((la[ok] / lb[ok]).median()) if ok.any() else float('nan')
                out[f'n{W}'] = int(ok.sum())
            port[f] = out
            if f in TWINS:
                lim = PORT_MIN_PAIRED if g5 else 1
                band = PORT_LO <= out[20] <= PORT_HI
                parts.append(f'{f} m20 {out[20]:.3f} (n {out["n20"]}) m50 {out[50]:.3f}{"" if PORT_LO <= out[50] <= PORT_HI else " [W 50 outside band, written, not a FAIL]"}')
                if out['n20'] < lim:
                    fails.append(f'{f}: {out["n20"]} paired < {lim}, not evaluable')
                elif not band:
                    fails.append(f'{f}: m20 {out[20]:.3f} outside [{PORT_LO:.3f}, {PORT_HI:g}]')
            else:
                parts.append(f'{f} vs 2D e0p (no twin, logged): m20 {out[20]:.3f} m50 {out[50]:.3f}')
        if not dref_ok:
            fails.append('dref is not 1 (entry) on both sides')
        ptext = '; '.join(parts) + ('' if not fails else ' -> ' + '; '.join(fails))
        if g5:
            pstat = PASS if not fails else FAIL
        else:
            pstat = LOGGED
        if not g5 and fails:
            ptext += f' ({tag}: logged only)'
    rep.add('P', pstat, ptext, required=g5)

    # ---- N own bound and NEES: logged only ----
    parts = []
    for f in FLY:
        x = fx[fx.flyer == f]
        if len(x):
            parts.append(f'{f} danger W20 {x[f'dg20_{I_C1}'].mean():.3f} W50 {x[f'dg50_{I_C1}'].mean():.3f} nees60 {x.nees60.median():.3g} nees3_60 {x.nees3_60.median():.3g}')
    x2 = fx[fx.flyer == 'e2cm']
    ref = f'; e2cm W 20 danger {x2[f'dg20_{I_C1}'].mean():.3f} next to the RN revision 12 reference <= {OWN_DANGER_REF:g} (a number, no PASS / FAIL)' if len(x2) else ''
    rep.add('N', LOGGED, 'own bound and NEES (logged): ' + '; '.join(parts) + ref, required=False)

    # ---- A (S6 only) the settings of the akf3 flyers as logged at build; every value is recomputed here from the published settings ----
    if s6:
        rep.add('A', *_check_a(R))

    # ---- D determinism (5g, same commit as 5f only) ----
    d = R[R.det.notna()]
    if not g5 or len(d) == 0:
        rep.add('D', NOT_EVAL, 'not evaluated (5f, or no 5f files given): stated', required=False)
    elif not (d.det_same_commit == 1).all():
        rep.add('D', NOT_EVAL, f'the 5g flights run on a different commit than 5f ({int((d.det_same_commit != 1).sum())} of {len(d)}): not evaluated, stated', required=False)
    else:
        rep.add('D', PASS if (d.det == 1).all() else FAIL, f'{int((d.det == 1).sum())} of {len(d)} flights on the 5f seeds equal 5f (isequal on env)', required=True)
    rep.show(log)
    rep.port = port
    return rep


def main(argv):
    flag = '--tests-green' in argv
    args = [a for a in argv if not a.startswith('--')]
    assert len(args) in (2, 3), __doc__
    fl = pd.read_csv(args[0], dtype={c: str for c in ('tag', 'flyer', 'nonentry_class', 'last_event', 'mode', 'commit')})
    ft = pd.read_csv(args[1])
    r2d = pd.read_csv(args[2]) if len(args) == 3 else None
    rep = evaluate(fl, ft, r2d, tests_green=flag)
    return {PASS: 0, FAIL: 1, 'INCOMPLETE': 2}[rep.verdict()]


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
