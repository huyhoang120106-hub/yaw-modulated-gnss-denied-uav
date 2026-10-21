function t3 = wpt3_params(p, w)
%WPT3_PARAMS Settings of WP-T3 (hybrid estimator A1h, tail-robust overbound).
%   t3 = WPT3_PARAMS(p, w), p = params_default(), w = WPR_PARAMS(p). Criterion fixed
%   before any result in analysis/decision_criterion_wpt3.md. Every value carries
%   SOURCE / ASSUMPTION / NO_SOURCE (PARAM_SOURCE_TAGS). t3.t2 = WPT2_PARAMS.
t3.t2 = wpt2_params(p, w);          % SOURCE: computed, WP-T2 settings (cells, seeds, levels)
t3.p1_seeds = 10101:10300;          % [-] SOURCE: user, 200 paired seeds for Part 1
t3.p1_sigma = 1.5;                  % [m/s] SOURCE: user, Part 1 at sigma_u = 1.5
t3.p1_levels = {'G0', 'G1', 'G2'};  % SOURCE: user, Part 1 levels
t3.p1_run_levels = {'G1', 'G2'};    % SOURCE: criterion file, G0 not rerun (A1h = A1 = E0 when q_c = 0)
t3.p1_names = {'A1', 'A1h'};        % SOURCE: user, A1 and the hybrid (E0 in the loop)
t3.dev_seeds = t3.t2.dev_seeds;     % [-] SOURCE: user, 300 development seeds (10001-10300)
t3.fresh_seeds = 60001:60200;       % [-] SOURCE: user, 200 new fresh validation seeds
t3.q = 0.975;                       % [-] SOURCE: user, 97.5% error quantile
t3.q_conf = 0.95;                   % [-] SOURCE: criterion file, one-sided 95% upper confidence bound (as WP-T2)
t3.rank = wpt2_rank(numel(t3.dev_seeds), t3.q, t3.q_conf);   % [-] SOURCE: computed, 298 of 300
end
