function c3 = wpc3_params(p, w)
%WPC3_PARAMS Settings of WP-C3 (time-varying overbound of H1, fresh-seed validation).
%   c3 = WPC3_PARAMS(p, w), p = params_default(), w = WPR_PARAMS(p). Criterion
%   fixed before any result in analysis/decision_criterion_wpc3.md. Every value
%   carries SOURCE / ASSUMPTION / NO_SOURCE (PARAM_SOURCE_TAGS).
c2 = wpc2_params(p, w);             % SOURCE: computed, WP-C2 settings (H1 scenario, chi^2, CP)
c3.c2 = c2;
c3.dev_seeds = w.seeds;             % [-] SOURCE: user, calibration on the development seeds 10001-10050
c3.fresh_seeds = 30001:30200;       % [-] SOURCE: user, 200 fresh validation seeds
c3.knots = [0 30 60 90 120];        % [s] SOURCE: user, knots of k(t) after t_loss
c3.grid_dt = 1;                     % [s] SOURCE: criterion file, 1 s points of the calibration and of T_safe
c3.k_step = 1e-3;                   % [-] SOURCE: criterion file, grid of the knot values (rounded up)
c3.k_min = 1;                       % [-] SOURCE: criterion file, inflation only
c3.cover = 0.95;                    % [-] SOURCE: user, coverage >= 95%
c3.cp_lower_min = 0.90;             % [-] SOURCE: user, lower 95% Clopper-Pearson bound >= 90%
c3.cp_alpha = 0.05;                 % [-] SOURCE: user, two-sided 95% interval
c3.t_eval = w.t_eval;               % [s] SOURCE: user, t_loss + 60 s and + 120 s
c3.widths = [5 15 30 50];           % [m] SOURCE: user, corridor half-widths for T_safe
c3.boot_n = 2000;                   % [-] SOURCE: criterion file, bootstrap resamples
c3.boot_seed = 1;                   % [-] SOURCE: criterion file, bootstrap seed
end
