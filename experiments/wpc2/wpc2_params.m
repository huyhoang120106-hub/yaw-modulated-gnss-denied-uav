function c2 = wpc2_params(p, w)
%WPC2_PARAMS Settings of WP-C2 (remaining b_a bias, covariance overbounding).
%   c2 = WPC2_PARAMS(p, w), p = params_default(), w = WPR_PARAMS(p). Criterion
%   fixed before any result in analysis/decision_criterion_wpc2.md. Every value
%   carries SOURCE / ASSUMPTION / NO_SOURCE (PARAM_SOURCE_TAGS).
c = wpc_params(p, w);               % SOURCE: computed, WP-C settings (A1 noise, conditions)
c2.c = c;
c2.seeds = w.seeds;                 % [-] SOURCE: user, development seeds 10001-10050
c2.fresh_seeds = 20001:20050;       % [-] SOURCE: user, validation seeds for Part 2
c2.pre_sweep_periods = 2;           % [-] ASSUMPTION: H1 sweeps over the last 2 periods before t_loss (as Gate 2 diagnostic D2)
c2.sweep_period = 4*w.yaw_amp/w.yaw_rate;   % [s] SOURCE: computed, alternating sweep period (24 s)
c2.h3_factor = 2;                   % [-] SOURCE: user, GNSS phase 2x longer (H3)
c2.dryden = [p.wind.L_u, p.wind.V_min];   % [m, m/s] SOURCE: computed, PLAN.md Dryden scale length and V_min (H2)
c2.help_ba = 0.10;                  % [-] SOURCE: criterion file, helpful: median b_a at t_loss >= 10% lower than A1
c2.help_nees = 0.05;                % [-] SOURCE: criterion file, or NEES share >= 5 points higher
c2.help_err = 0.10;                 % [-] SOURCE: criterion file, and median error not > 10% worse than A1
c2.cover = 0.95;                    % [-] SOURCE: user, 95% ellipse covers >= 95% of the errors
c2.chi2_2_95 = 5.991464547;         % [-] SOURCE: computed, chi^2 quantile 0.95 with 2 dof (-2 ln 0.05)
c2.k_min = 1;                       % [-] SOURCE: criterion file, inflation only (k >= 1)
end
