function [b, p, g] = obsk_params()
%OBSK_PARAMS Settings of stage OBS-K (analysis/staged/env/OBSK_criteria.md): is the drag scale k_d
%   separable from the wind and the accelerometer bias at the GNSS loss of the ENV flights, and does
%   a yaw sweep (or a speed modulation) before the loss separate them?
%   [b, p, g] = OBSK_PARAMS(): p = params_default() with the SK8 + Pixhawk 4 values of the ENV
%   flights (WPN_SK8PX4, 'WORST'); b = BND_PARAMS(p) (the WP1 posterior-CRB model) with the
%   overrides below; g = the grid of cases.
%   The posterior CRB is the covariance of the consistent filter of the TRUTH model (BND_F, BND_H):
%   the information the GNSS phase carries, independent of any estimator's tuning.
root = add_project_paths();
addpath(fullfile(root, 'experiments', 'wpr'));
addpath(fullfile(root, 'experiments', 'wpn'));
p = params_default();
w = wpr_params(p);
c0 = sk8_px4_params(p);
[p, w] = wpn_sk8px4(p, w, c0, 'WORST');   % SOURCE: the ENV flights' platform (env_run)
b = bnd_params(p);
b.q_bg = c0.imu.q_bg;               % [rad/s/sqrt(s)] SOURCE: SK8_PX4_PARAMS, E0 gyro-bias random walk (as WPN_SK8PX4 w.est.q_bg)
b.drag_scale_sigma = 1;             % [-] NUMERIC: broad prior on k_d (relative), so the bound reflects the data, not the prior
b.T_end = 1;                        % [s] NUMERIC: the CRB is read at t_loss; the grid ends just after it
b.T_metric = 1;                     % [s] NUMERIC: feasibility window of BND_TRAJ (not used: OBSK_TRAJ sets its own)
b.T_drift = 1;                      % [s] NUMERIC: not used (no outage readings)
b.t_lead = 0;                       % [s] NUMERIC: not used (OBSK_TRAJ gives the whole path)
b.wpr = w;                          % ENV pre-loss reference (WPR_REFERENCE): hover, figure-eight, straight North at w.V
b.V = w.V;                          % [m/s] SOURCE: WPR_PARAMS, ENV path ground speed (5 m/s)
L = mil_low_altitude(p.wind.altitude, p.wind.mil);   % [m] SOURCE: MIL-F-8785C length scale, as the ENV synthetic winds
g.L = L;
% --- grid -------------------------------------------------------------------------------------
g.t_loss = [120 360 600];           % [s] SOURCE: ENV t_loss ~ U(120, 600) (WPN_PARAMS n.t_loss_range): ends and middle
g.t_loss_primary = 360;             % [s] CHECK: primary reading (middle of the range)
g.sigma_u = [0 0.5 1.0];            % [m/s] SOURCE: ENV cells: 0 = steady mean (reference), 0.5 = dry05 / vk05, 1.0 = dry10 (sigma_u)
g.w_speed = 2;                      % [m/s] SOURCE: ENV synthetic mean wind speed (env_run syn: 2 m/s)
g.w_dir = (0:45:315)*pi/180;        % [rad] SOURCE: ENV wind direction uniform per seed; 8 directions, course North
g.dwdt = [1e-4 0.01];               % [m/s^2] RANGE: mean-wind rate std; 1e-4 = constant mean (ENV synthetic truth, primary), 0.01 = WP1 decision value (drifting mean)
g.dwdt_primary = 1e-4;              % [m/s^2] CHECK: primary
g.cases = {'S0', 'S1', 'S2'};       % S0 ENV (heading held); S1 + yaw sweep; S2 + speed modulation (before t_loss)
g.T_exc = 48;                       % [s] SOURCE: computed, two periods of the +/-180 deg, 30 deg/s sweep (4 amp / rate = 24 s), ending at t_loss with the heading back at psi0
g.sweep_amp = p.yaw.amp;            % [rad] SOURCE: params_default p.yaw.amp (+/-180 deg, PLAN.md)
g.sweep_rate = p.yaw.rate;          % [rad/s] SOURCE: params_default p.yaw.rate (30 deg/s, PLAN.md)
g.speed_dV = 2;                     % [m/s] SOURCE: BND_PARAMS b.traj.aggr_dV (speed 5 +/- 2 m/s)
g.speed_T = 24;                     % [s] CHECK: speed-modulation period = the sweep period (same window, two periods)
g.speed_ramp = 4;                   % [s] NUMERIC: smooth on / off of the speed modulation (minimum-jerk envelope)
g.e_kd = [NaN 0.79 1.63];           % [-] CHECK: kdall's drag-scale error at the loss per sigma_u (ENVG_summary_output.txt, median scale / true - 1):
                                    %     0.5: dry05 1.79 (vk05 2.40; the smaller is used), 1.0: dry10 2.63; steady / calm 1.00 / 1.05 (reported only)
end
