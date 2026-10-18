function d = wpg_check_gusts_off(seed)
%WPG_CHECK_GUSTS_OFF Largest difference between G1 and E0 with the gust off.
%   d = WPG_CHECK_GUSTS_OFF(seed): the WP-R run of the seed with the gust off in
%   the truth and in the estimator model (p.proto2d.gust.sigma = 0); returns
%   max |G1 - E0| over all states and log times and the same for the covariance
%   diagonal (d(1), d(2)). Required check of analysis/decision_criterion_wpg.md.
root = add_project_paths();
addpath(fullfile(root, 'experiments', 'wpr'));
addpath(fullfile(root, 'experiments', 'wpg'));
p = params_default();
p.proto2d.gust.sigma = 0;
w = wpr_params(p);
g = wpg_params(p, w);
D = wpr_simulate(p, w, seed);
em = D.em;
nk = D.nk;
[x, P] = wpr_init(D.z0{1}, D.z0{2}, D.z0{3}, em);
o = struct('gust_avg', true, 'tau_w', g.tau_w, 'consider', []);
d = [0 0];
for k = 1:nk
    zg = [];
    if ~isnan(D.gnss(1, k))
        zg = D.gnss(:, k);
    end
    [x, P] = wpg_step(x, P, D.gyro(:, k), D.am(:, k), zg, em, o);
    if mod(k, D.n_log) == 0
        j = k/D.n_log + 1;
        d = max(d, [max(abs(x - D.e0.x(:, j))), max(abs(diag(P) - D.e0.Pd(:, j)))]);
    end
end
fprintf('seed %d, gust off: max |G1 - E0| state %.3g, covariance diagonal %.3g\n', seed, d);
end
