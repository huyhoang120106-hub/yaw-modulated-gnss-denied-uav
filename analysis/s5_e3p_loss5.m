function out = s5_e3p_loss5(seed)
%S5_E3P_LOSS5 Diagnostic of T-e0p1 (B), not a stage result: one short loss flight per seed, e0p (drag fusion on) vs e0p_def (off).
%   30 s flown, GNSS lost at 8 s (TEST ONLY t_loss override), Dryden wind 3, 1 m/s, as tests/test_e3p.m section 8b. Prints the position
%   error of the flyer's estimate at the loss and at the end (22 s later), the final wind estimate and its error against the true wind.
root = add_project_paths();
for d = {'wpr', 'wpn', 'p3d', 'p2'}
    addpath(fullfile(root, 'experiments', d{1}));
end
p = params_default();
c = sk8_px4_params(p);
pw = wpn_sk8px4(p, wpr_params(p), c, 'WORST');
p3 = p3_sk8px4(p3_params(pw), c);
mp = p3_mission_params(pw, p3);
n3 = p3n_params(pw, p3);
dt = 1/pw.imu.rate;
wind = struct('mean', [3; 1; 0], 'sigma_u', 1);
cfg = struct('mode', 'flyer', 'c', c, 'T_draw', 60, 'wind', wind, 'wind_nom', struct('mean', [3; 1; 0], 'sigma', 1), ...
    'truth_drag', 'mp', 'pre_fig8', true, 't_loss', 8);
out = [];
for fname = {'e0p', 'e0p_def'}
    [S, C] = p3n_setup(pw, p3, mp, n3, seed, fname{1}, [], cfg);
    S = p3n_advance(S, round(30/dt), C);
    nl = S.ntr;
    e = sqrt(sum((S.tr.pf(:, 1:nl) - S.tr.p(:, 1:nl)).^2, 1));
    lg = p3n_flyer_log(S.F);
    fprintf('seed %d %-8s: err at loss %.2f m, end %.2f m (max %.2f), wind_hat (%.2f, %.2f), wind_true_end (%.2f, %.2f), drag fusion %d\n', ...
        seed, fname{1}, e(9), e(end), max(e), lg.wind(1), lg.wind(2), S.tr.wind(1, nl), S.tr.wind(2, nl), S.F.s.wind_on);
    out = [out; e(9), e(end)]; %#ok<AGROW>
end
end
