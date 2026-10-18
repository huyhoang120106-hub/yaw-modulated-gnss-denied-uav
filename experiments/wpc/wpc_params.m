function c = wpc_params(p, w)
%WPC_PARAMS Settings of WP-C (truth-model PCRB, consistency ablation A1-A4).
%   c = WPC_PARAMS(p, w), p = params_default(), w = WPR_PARAMS(p). Criterion and
%   definitions fixed before any result in analysis/decision_criterion_wpc.md.
%   Every value carries SOURCE / ASSUMPTION / NO_SOURCE (PARAM_SOURCE_TAGS).
c.seeds = w.seeds;                  % [-] SOURCE: user, same seeds as WP-R / WP-G (10001-10050)
c.t_eval = w.t_eval;                % [s] SOURCE: user, t_loss + 60 s and + 120 s
c.nees_band = w.nees_band;          % [-] SOURCE: computed, as WP-R / WP-G
c.nees_frac_min = 0.90;             % [-] SOURCE: user, same conditions as WP-G
c.nees_window = [0 120];            % [s] SOURCE: criterion file, as WP-G
c.gap_max = 0.30;                   % [-] SOURCE: user, as WP-G, against the truth-model PCRB
c.err_red_min = 0.20;               % [-] SOURCE: user, as WP-G
c.ba_sigma_ok = 2;                  % [-] SOURCE: criterion file, b_a residual at t_loss <= 2 sigma (removal rule)
c.T_leg = 2*w.yaw_amp/w.yaw_rate;   % [s] ASSUMPTION: one sweep leg at constant yaw rate (12 s); A1 noise matched over it
c.qc = w.est.sig0_c^2*c.T_leg;      % [s] SOURCE: computed, A1 tilt noise PSD per unit r^2: sigma_c^2 T_leg
c.names = {'A1', 'A2', 'A3', 'A1oc', 'A2oc', 'A3oc'};   % SOURCE: criterion file, A4 = the OC variant of the best of A1-A3
c.ref_names = {'E0', 'E4', 'G1', 'G3'};   % SOURCE: user, gaps recomputed against the truth-model PCRB (from the WP-G runs)
end
