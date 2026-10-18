function g = wpg_params(p, w)
%WPG_PARAMS Settings of WP-G (gust-consistent drag-aided estimator).
%   g = WPG_PARAMS(p, w), p = params_default(), w = WPR_PARAMS(p). Criterion and
%   estimator definitions fixed before any result in
%   analysis/decision_criterion_wpg.md. Every value carries SOURCE / ASSUMPTION /
%   NO_SOURCE (PARAM_SOURCE_TAGS checks this file).
g.seeds = w.seeds;                  % [-] SOURCE: user, same seeds as WP-R (10001-10050)
g.t_eval = w.t_eval;                % [s] SOURCE: user, t_loss + 60 s and + 120 s
g.nees_band = w.nees_band;          % [-] SOURCE: computed, as WP-R (2 dof, mean over N = 50)
g.nees_frac_min = 0.90;             % [-] SOURCE: user, NEES inside the band >= 90% of the time
g.nees_window = [0 120];            % [s] SOURCE: criterion file, (t_loss, t_loss + 120 s] on the 1 s grid
g.gap_max = 0.30;                   % [-] SOURCE: user, gap to the position PCRB <= 30%
g.err_red_min = 0.20;               % [-] SOURCE: user, current position error >= 20% below E0 (median)
g.ba_sigma_ok = 2;                  % [-] SOURCE: criterion file, share of seeds with b_a residual below 2 sigma (reported)
g.tau_w = 600;                      % [s] ASSUMPTION: mean-wind reversion time after t_loss, a 10-minute averaging period
g.names = {'E0', 'E4', 'G1', 'G2', 'G3', 'G3c'};   % SOURCE: user (E0, E4, G1-G3) and criterion file (G3c, logged)
g.decide = {'G1', 'G2', 'G3'};      % SOURCE: user, estimators judged against the criterion
end
