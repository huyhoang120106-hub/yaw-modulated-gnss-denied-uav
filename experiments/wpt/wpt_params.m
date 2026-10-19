function t = wpt_params(p, w)
%WPT_PARAMS Settings of WP-T (T_safe regime map of H1 + k(t)).
%   t = WPT_PARAMS(p, w), p = params_default(), w = WPR_PARAMS(p). Criterion fixed
%   before any result in analysis/decision_criterion_wpt.md. Every value carries
%   SOURCE / ASSUMPTION / NO_SOURCE (PARAM_SOURCE_TAGS). The IMU levels come from
%   WP1BS_PARAMS (one source per level); t.cells lists the 9 cells.
t.c3 = wpc3_params(p, w);           % SOURCE: computed, WP-C3 calibration and validation settings (H1 + k(t))
t.s = wp1bs_params(p);              % SOURCE: computed, WP1b-sourced IMU levels G0, G1, G2
t.sigma_u = [0.5 1.0 1.5 2.5];      % [m/s] SOURCE: user, gust sigma_u grid
t.levels = {'G1', 'G0'};            % SOURCE: user, IMU levels crossed with sigma_u
t.extra_level = 'G2';               % SOURCE: user, ICM datasheet thermal worst case (WP1b-sourced G2) ...
t.extra_sigma = 1.5;                % [m/s] SOURCE: user, ... at sigma_u = 1.5 only
t.dev_seeds = w.seeds;              % [-] SOURCE: user, N = 50 development seeds for k(t) (10001-10050)
t.fresh_seeds = 40001:40100;        % [-] SOURCE: user, N = 100 fresh validation seeds (disjoint from all earlier seeds)
t.recal_rank = numel(t.dev_seeds);  % [-] SOURCE: criterion file, recalibration covers every development seed (50th order statistic)
t.ref_level = 'G1';                 % SOURCE: criterion file, G1 at sigma_u = 1.5 is the WP-C2 / WP-C3 configuration ...
t.ref_sigma = p.proto2d.gust.sigma; % [m/s] SOURCE: computed, ... (= params_default sigma_u) ...
t.ref_dev_file = 'wpc2_H1.mat';     % SOURCE: criterion file, ... whose development runs are reused if they reproduce
t.fig_width = 50;                   % [m] SOURCE: user, figure of T_safe(50 m)
t.iqr = [0.25 0.75];                % [-] SOURCE: user, IQR (25th / 75th percentiles)

t.cells = wpt_cells(t.levels, t.sigma_u, t.extra_level, t.extra_sigma);   % SOURCE: computed, the 9 cells (level x sigma_u, plus G2 at 1.5 m/s)
end
