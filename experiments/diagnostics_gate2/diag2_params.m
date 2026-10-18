function d = diag2_params(p)
%DIAG2_PARAMS Settings of the Gate 2 diagnostics (logged only; no gate decision).
%   d = DIAG2_PARAMS(p), p = params_default(). Gate 2 failed (PR #1); these
%   cases look for the cause. They do not change Gate 2, its thresholds or its
%   seeds. Every value carries SOURCE / ASSUMPTION / NO_SOURCE as in
%   config/params_default.m (PARAM_SOURCE_TAGS checks this file too).
%
%   Cases (same seeds and scenario as Gate 2 unless stated):
%     D0   Gate 2 setup (reference)
%     D1   ideal gyro geometry: gyro scale factors and cross-axis zero
%     D2   option A: the alternating sweep also during the GNSS phase
%     D3   option A+B: D2 plus estimator states for the gyro scale factor
%          (z) and the cross-axis terms that couple the yaw rate into x, y
%     D4a  Gate 2 setup with Psi = +/-90 deg after t_loss
%     D4b  Gate 2 setup with Psi = +/-45 deg after t_loss
%   Psi changes only the alternating policy, so D4a and D4b reuse the
%   fixed-yaw runs of D0 (field fixed_from).
%   In D2 and D3 the GNSS-phase sweep applies to both policies, so the two
%   share everything before t_loss, as in Gate 2.
d2r = pi/180;                       % [rad/deg] SOURCE: definition of the degree

d.seeds = p.proto2d.mc.dev_seed0 + (0:49);   % [-] SOURCE: user (2026-10-14), N = 50 on the development seeds
d.log_dt = 0.5;                     % [s] ASSUMPTION: finer than Gate 2 (1 s) to catch tilt peaks; sweep period 6 s at 45 deg
d.t_report = p.proto2d.t_report;    % [s] SOURCE: computed, as Gate 2 (30/60/120 s after t_loss)
d.nees_window_after = [0 p.proto2d.t_gate];   % [s] SOURCE: computed, as Gate 2 criterion (3)
d.nees_window_before = p.proto2d.gate.nees_window_gnss;   % [s] SOURCE: computed, as logged by check_phase2
d.fte_window_after = [0 p.proto2d.t_gate];    % [s] ASSUMPTION: FTE increase over the outage up to the gate time
d.boot_n = 2000;                    % [-] ASSUMPTION: bootstrap resamples of the seeds for the 95% interval of the 60 s ratio
d.boot_seed = 1;                    % [-] ASSUMPTION: seed of the bootstrap draws (RAND_STREAM)
d.pre_sweep_periods = 2;            % [-] ASSUMPTION: D2, D3 sweep over the last 2 periods before t_loss (from t = 12 s at 180 deg)
% D3 extra estimator states: s_z (gyro z scale factor), c = [S_xz; S_yz]
% (x, y gyro response to the yaw rate). The other gyro terms multiply the
% roll and pitch rates, small in hover. Accelerometer scale factors are left
% out: they scale the measured drag exactly as the +/-15% drag-model error
% does, so the two cannot be told apart.
d.aug_sig0 = [p.imu.gyro.scale_bound; p.imu.gyro.cross_axis_bound*[1; 1]]/sqrt(3);   % [-] SOURCE: computed, std of the uniform ICM bounds (Table 1)

% Wind non-stationarity sweep (DIAG2_WIND_SWEEP): the D2 setup (sweep also with
% GNSS) under other winds. OU family: truth gust sigma x tau, the filter's
% gust model follows with its +/-20% mismatch (Phase 2 rule). Ramp family: no
% gusts, mean wind drifting linearly from t = 0 in a direction drawn per seed;
% the filter either follows the truth (no gust model, only the Gate 2
% mean-wind random walk: the drift is not modelled) or keeps the Phase 2 gust
% model (the drift is covered by a gust model it does not match).
d.wind.base = 'D2';                 % [-] SOURCE: user (2026-10-14), sweep on the D2 setup
d.wind.ou_sigma = [0.25 0.5 1.0 1.5];   % [m/s] SOURCE: user (2026-10-14)
d.wind.ou_tau = [14 40 100];        % [s] SOURCE: user (2026-10-14)
d.wind.ramp = [0 0.002 0.005 0.01 0.02 0.05];   % [m/s^2] SOURCE: user (2026-10-14), no gusts
d.wind.ramp_tau = p.proto2d.gust.tau;   % [s] SOURCE: computed, = Phase 2 gust tau; no effect with sigma = 0
d.wind.ramp_filters = {'truth', 'phase2'};   % [-] ASSUMPTION: filter gust model in the ramp family, see above ('phase2' added to show how much the result depends on it)
d.wind.T_eff = p.proto2d.t_gate;    % [s] SOURCE: computed, = Gate 2 time (60 s): horizon of the effective drift rate of an OU wind
d.wind.ratio_req = p.proto2d.gate.tse_ratio_min;   % [-] SOURCE: computed, = Gate 2 threshold 1.5 (used for the map only)

d.cases(1) = struct('name', 'D0', 'desc', 'Gate 2 setup (reference)', ...   % SOURCE: user (2026-10-14), D0
    'gyro_ideal', false, 'pre_sweep', false, 'aug', false, 'amp', p.yaw.amp, ...
    'policies', {{'fixed', 'alternating'}}, 'fixed_from', '');
d.cases(2) = struct('name', 'D1', 'desc', 'ideal gyro geometry', ...         % SOURCE: user (2026-10-14), D1
    'gyro_ideal', true, 'pre_sweep', false, 'aug', false, 'amp', p.yaw.amp, ...
    'policies', {{'fixed', 'alternating'}}, 'fixed_from', '');
d.cases(3) = struct('name', 'D2', 'desc', 'A: sweep also with GNSS', ...    % SOURCE: user (2026-10-14), D2
    'gyro_ideal', false, 'pre_sweep', true, 'aug', false, 'amp', p.yaw.amp, ...
    'policies', {{'fixed', 'alternating'}}, 'fixed_from', '');
d.cases(4) = struct('name', 'D3', 'desc', 'A+B: D2 + gyro scale/cross-axis states', ...   % SOURCE: user (2026-10-14), D3
    'gyro_ideal', false, 'pre_sweep', true, 'aug', true, 'amp', p.yaw.amp, ...
    'policies', {{'fixed', 'alternating'}}, 'fixed_from', '');
d.cases(5) = struct('name', 'D4a', 'desc', 'Gate 2 setup, Psi = 90 deg', ...   % SOURCE: user (2026-10-14), D4
    'gyro_ideal', false, 'pre_sweep', false, 'aug', false, 'amp', 90*d2r, ...
    'policies', {{'alternating'}}, 'fixed_from', 'D0');
d.cases(6) = struct('name', 'D4b', 'desc', 'Gate 2 setup, Psi = 45 deg', ...   % SOURCE: user (2026-10-14), D4
    'gyro_ideal', false, 'pre_sweep', false, 'aug', false, 'amp', 45*d2r, ...
    'policies', {{'alternating'}}, 'fixed_from', 'D0');
end
