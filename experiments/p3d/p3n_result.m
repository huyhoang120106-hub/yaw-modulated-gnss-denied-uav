function r = p3n_result(R, fname)
%P3N_RESULT The result struct of one S5 3D flight (CLAUDE.md rule 7; ticket T-L): t, x_true, x_hat, P_diag, events,
%   params, seed, plus the 2D file layout the summaries read (S3_SUMMARY, NM_SUMMARY, OC_NEES, AP_EXPORT):
%   bank = {fname} (the flyer at bank index 1), t_loss, and mis.mr (leg 'nm': entered, t_entry, T_relearn, fallback, S.env).
%   r = P3N_RESULT(R, fname), R from P3N_MISSION. t [s after the first loss, 1 Hz]; x_true, x_hat 3 x n (N, E, D);
%   P_diag 3 x n (the flyer's position variances N, E, D); events: R.events (t_loss, t_det, t_regain, ...);
%   params: mission values, the truth drag (log only), the estimator's draws. Truth is in x_true and the error rows of
%   env for the log only. Per flight scalars frac_sat, frac_clamp, geom, and the whole env.
S = R.S;
C = R.C;
env = S.L.env;
ev = R.events;
r.seed = C.D.seed;
r.flyer = fname;
r.bank = {fname};
r.t_loss = C.D.t_loss;
r.t = env.t;
r.x_true = [env.pt; env.ptz];
r.x_hat = r.x_true + [env.ev(3:4, :); env.ez];
Pn = env.Pp(4:6, :);
r.P_diag = [Pn(1, :); Pn(3, :); env.Pz(1, :)];
r.events = ev;
r.params = struct('M', C.M, 'truth_D1', diag(C.pl.D1), 'truth_D2', diag(C.pl.D2), 'u_drag', C.D.u_drag, ...
    'u_gust', C.D.u_gust, 'u_td', C.D.u_td, 'mode', C.mode);
if C.oracle
    % stage C0 (C0_criteria.md Section 2): an oracle flight is labelled; its reads are logged (t_read, n_future, ...). A real flight has neither
    r.params.mode = 'oracle';
    r.oracle = S.F.o;
    r.oracle.k_end = S.k;                   % the last step flown: O-full must have written the wind on k_end - k_read + 1 steps
end
if isfield(S.F, 's') && isfield(S.F.s, 'hd')
    r.hd = S.F.s.hd;                        % flyer e0p_def_hd: heading samples fused / rejected / yaw resets (S78_criteria.md Section 19)
end
if isfield(R, 'speed')
    r.speed = R.speed;                      % stage SPEED: the pass speed, the flyer's own plan and the wait of the reference (P3N_MISSION, PASS_SPEED)
end
r.geom = R.geom;
r.regained = R.regained;
r.entered = R.entered;
r.fallback = R.fallback;
r.out = logical(R.out);                     % the flight ended at e_stop (the flyer beyond it), S5 check C1
r.cfg_sim = struct();                       % the setup overrides of this flight; P3N_RUN writes its own (empty in a judged flight)
r.commit = getenv('GITHUB_SHA');            % the commit of the run on GitHub, '' elsewhere
r.frac_sat = S.nsat/max(S.k, 1);
r.frac_clamp = S.ncl/max(S.k, 1);
r.env = env;
mr = struct('man', 0, 't_det', ev.t_det, 'regained', R.regained, 't_regain', ev.t_regain, 'emax_ret', NaN, ...
    'entered', R.entered, 't_entry', ev.t_entry, 'T_relearn', ev.n_loops*C.mis.T8, 'S', struct('env', env), ...
    'leg', 'nm', 'err', struct('ba', NaN), 'fallback', R.fallback);
if ~R.regained
    mr = mr([]);                            % 2D: not regained, no final pass (NM_SUMMARY counts it as not entered)
end
r.mis = struct('mr', mr);
end
