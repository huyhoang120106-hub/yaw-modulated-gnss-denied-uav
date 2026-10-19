function t2 = wpt2_params(p, w)
%WPT2_PARAMS Settings of WP-T2 (robust k(t), yaw contribution, G2 diagnosis).
%   t2 = WPT2_PARAMS(p, w), p = params_default(), w = WPR_PARAMS(p). Criterion fixed
%   before any result in analysis/decision_criterion_wpt2.md. Every value carries
%   SOURCE / ASSUMPTION / NO_SOURCE (PARAM_SOURCE_TAGS). t2.t = WPT_PARAMS (cells,
%   IMU levels, WP-C3 settings).
t2.t = wpt_params(p, w);            % SOURCE: computed, WP-T cells and settings (unchanged)
t2.dev_seeds = 10001:10300;         % [-] SOURCE: user, 300 development seeds
t2.dev_old = 10001:10050;           % [-] SOURCE: criterion file, existing WP-T development runs (same code)
t2.dev_new = 10051:10300;           % [-] SOURCE: computed, development seeds run in WP-T2
t2.fresh_seeds = 50001:50200;       % [-] SOURCE: user, 200 new fresh validation seeds
t2.q = 0.95;                        % [-] SOURCE: user, 95% error quantile
t2.q_conf = 0.95;                   % [-] SOURCE: user, one-sided 95% upper confidence bound (order statistic)
t2.rank = wpt2_rank(numel(t2.dev_seeds), t2.q, t2.q_conf);   % [-] SOURCE: computed, 292 of 300
t2.yaw_sigma = 1.5;                 % [m/s] SOURCE: criterion file, Parts 2 and 3 at sigma_u = 1.5 (user, Part 3)
t2.yaw_levels = {'G0', 'G1', 'G2'}; % SOURCE: user, each IMU level
t2.yaw_seeds = 10101:10300;         % [-] SOURCE: criterion file, 200 seeds (CLAUDE.md N = 200), H1 arm from the Part 1 runs
t2.fixed = 'F';                     % SOURCE: user, fixed heading in the GNSS phase (WPC2_SCENARIO 'F')
t2.diag_levels = {'G2', 'G1'};      % SOURCE: user, G2 diagnosis; G1 as context (criterion file)
t2.diag_names = {'A1', 'H4a', 'Ct'};   % SOURCE: criterion file, c off / tilt on, c off / tilt off, c on / tilt on (E0 in the loop: c on / tilt off)
end
