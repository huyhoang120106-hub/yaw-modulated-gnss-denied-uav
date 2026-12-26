function fc = p3n_flyers(name, p, p3)
%P3N_FLYERS Named flyer configurations of stage S5 (S5_design.md Section 1; ticket T-M).
%   fc = P3N_FLYERS(name, p, p3): the configuration of one flyer, a struct with
%     kind   'e3x' | 'akf3' | 'e3p' | 'e3o'   (which estimator family P3N_FLYER_STEP runs)
%     path   'nm' (the NM mission's figure-eight: designed half width, heading held, calibration on the last loop;
%            every NM-path competitor) | 'ours' (n3.mis.ours: wide figure-eight with heading changes, all loops)
%     em     struct of overrides handed to E3X_MODEL (d0, D1, kd_meas, q_wz, sig0_wz); empty: E0-3D settings
%   The run inputs the estimator may know (n3.e3x, the estimator draws, the nominal wind) are added by P3N_SETUP.
%   'e2oi3', 'e2of3' (stage C0, ticket C0-1: the oracle flyers, kind 'e3o', fc.oracle = their settings; no real flyer has the field oracle),
%   'e3x0' (ticket T-M), 'e2cm', 'e0cm' (ticket T-Q, horizontal law), 'iaer', 'iaert', 'vb', 'vbt' (ticket T-A), 'iaer100', 'iaert100' (S6 ticket W1: iaer / iaert with the IAE window
%   N = 100, the journal setting of Mohamed & Schwarz 1999 p. 200; AKF_MEMORY scale 5 of the published 20). TODO(T-e0p1): configurations of the e3p kind
%   are added by their tickets, each with the class tags below. fc.post (optional struct): overrides of the E2 post block's
%   settings (E1G_PARAMS) handed to E3G_POST_INIT; empty = no post block (e3x0).
%   'e2cm2', 'e0cm2', 'iaer2', 'iaert2', 'iaer1002', 'iaert1002', 'vb2', 'vbt2' (E2 v2 base): the base flyer plus fc.vel = true (GNSS velocity fused).
%   'e2cm3', 'e0cm3' (E2 v3, the L28 fix): the v2 base flyers with fc.post.e2_v3 (sensor-only body z airspeed, known-noise law fit).
%   'e2cm5', 'e0cm5' (E2 v5, user 2026-12-21): the v3 flyers on the strapdown base (fc.strap: velocity predicted from the accelerometer, drag only as a measurement; E2v5_design.md).
%   'iaer5', 'iaert5', 'iaer1005', 'iaert1005', 'vb5', 'vbt5' (user 2026-12-22): the v2 competitors on the SAME strapdown base as e2cm5 (fc.strap, AKF5_STEP; AKF5_design.md).
%   'e2oxoff5', 'e2oxw25', 'e2oxw35' (C0_criteria.md Section 9): e2oi5 with the drag measurement off / the wind noise x 2 / x 3 in the outage; oracles, never estimators.
%   'e2oi5', 'e2of5' (user 2026-12-22, "Lam muc tran 3D"; C0_criteria.md Section 7): the same two oracles built from e2cm5 (the strapdown base) instead of e2cm.
%   '<base>_q05', '_q10', '_med', '_pool' (run fc, user 2026-12-22; FC_criteria.md): a rival on the strapdown base (e0cm5, iaer5 ... vbt5) with a CONSTANT wind law (P3N_WLAW) instead of the
%   E0 values; '<base>_our': an IAE / VB flyer on our calibration path; 'e0p_def_cm': the PX4 port with a clean magnetometer. fc.base = the base flyer's name.
%   'e0p_def_hd' (user 2026-12-23; S78_criteria.md Section 19): the PX4 port given the SAME heading sample as E2, IAE and VB through PX4's own yaw fusion, no magnetometer fused.
%   '<flyer>_v05', '_v08', '_v11', '_v14' (stage SPEED, user 2026-12-24; SPEED_criteria.md): the same flyer whose final pass is flown at 5, 8, 11, 14 m/s; '<flyer>_va': at the speed
%   it chooses itself (P3N_SPEED_PLAN). fc.pass (struct v, auto) is read by the mission only; the estimator is the flyer's, unchanged.
%   'crc5', 'crc5n', 'crc5x' (user 2026-12-24, "Them Crocoll"; CRC_criteria.md): the quadrotor vehicle-model rival of Crocoll (diss. KIT 2015, ch. 6, horizontal drag model) on the strapdown base:
%   as published / + noise awareness / everything e0cm5 has; the drag coefficients are estimated in the filter from take-off on (E5X_KD_FREE). 'crc5n_pool', 'crc5x_pool': with the pooled constant wind law.
%   'e2cm5_l060', '_l120', '_l300' (user 2026-12-26, "Viet luat hoc gio"; LEARN_criteria.md): e2cm5 whose wind law is learned from the last 60, 120, 300 s of its own observed wind only
%   (fc.post.e2_win; e2cm5 itself: 900 s). Nothing else differs. For a sensitivity table; e2cm5 stays as it is.
%   p, p3 are the params of the run (unused by e3x0; later configurations derive values from them).
tok = regexp(name, '^(.+)_v(05|08|11|14|a)$', 'tokens', 'once');       % [-] NUMERIC: flyer and speed key of the stage SPEED
if ~isempty(tok)
    fc = pass_variant(tok{1}, tok{2}, p, p3);   % [-] NUMERIC: the flyer unchanged, only the speed of its final pass
    fc.name = name;                 % [-] NUMERIC: label
    return;
end
tok = regexp(name, '^(.+)_(q05|q10|med|pool|our|cm|hd)$', 'tokens', 'once');   % [-] NUMERIC: base flyer and variant key of the run fc
if ~isempty(tok)
    fc = fair_variant(tok{1}, tok{2}, p, p3);   % [-] NUMERIC: the base flyer with one change
    fc.name = name;                 % [-] NUMERIC: label
    return;
end
tok = regexp(name, '^e2cm5_l(060|120|300)$', 'tokens', 'once');        % [-] NUMERIC: learning window of the wind law [s]
if ~isempty(tok)
    fc = p3n_flyers('e2cm5', p, p3);            % [-] NUMERIC: E2 v5
    fc.post.e2_win = str2double(tok{1});        % [s] RANGE: 60, 120, 300 s against the 900 s of E1G_PARAMS (LEARN_criteria.md Section 2)
    fc.name = name;                 % [-] NUMERIC: label
    return;
end
switch name
    case 'e3x0'
        fc.kind = 'e3x';            % [-] NUMERIC: E0-3D settings on the e3x core (every extension off)
        fc.path = 'nm';             % [-] NUMERIC: the NM mission's own figure-eight
        fc.em = struct();           % [-] NUMERIC: no override of E3X_MODEL, so e3x equals E0-3D (check E of T-E)
    case {'e2cm', 'e0cm'}
        % stage RN revision 3 / 4 (RN_criteria.md; wpn_simulate.m:2927-2943): OURS = E2 YC (the wind law identified in flight from
        % the observed wind, the drag calibrated on the whole series, its claimed uncertainty carried as accelerometer noise
        % 'inflate', the accelerometer noise estimated, E3G_PRE) on our wide figure-eight with all loops; e0cm = e2cm WITHOUT its
        % mechanism (the law identified and used by the calibration, but the filter's wind slots stay nominal)
        fc.kind = 'e3x';            % [-] NUMERIC: the e3x core
        fc.path = 'ours';           % [-] NUMERIC: n3.mis.ours, wide figure-eight with heading changes, all loops (s3_cells e2cm / e0cm)
        fc.em = struct('kd_meas', 'inflate');   % [-] NUMERIC: stage KM (wpn_simulate.m:2937)
        fc.post = struct('e2', true, 'e2_obs', true, 'cal', true, 'cal_pre', false, 'cal_method', 'sm', 'cal_wind', 'filter', ...   % [-] NUMERIC: E2 v2 observed wind, whole-series fit, NM window after the return (env_run.m:113-116)
            'e2_apply', strcmp(name, 'e2cm'));   % e0cm: e2_apply false (wpn_simulate.m:2940-2946)
    case {'iaer', 'iaert', 'vb', 'vbt', 'iaer100', 'iaert100'}
        % stage G3e / RN (wpn_simulate.m:3084-3151): the competitors as a PX4 user would set them up: E0-std with the drag
        % calibrated by the batch fit on the NM window (as EKF2_BCOEF from a log, cal_wind 'filter'), NO noise awareness, NO gust
        % measurement, NO E2 law, kd a consider state; plus a published noise-adaptive block on R (AKF3_STEP): IAE-R (Mohamed &
        % Schwarz 1999) or VB-AKF (Sarkka & Nummenmaa 2009); suffix t: the source's epoch settings read as the same memory in seconds
        fc.kind = 'akf3';           % [-] NUMERIC: the e3x core with grouped adaptive updates
        fc.path = 'nm';             % [-] NUMERIC: the NM mission's own figure-eight (every NM-path competitor)
        fc.em = struct('kd_meas', 'schmidt');   % [-] NUMERIC: kd a consider state (wpn_simulate.m:3084-3090: the competitors have no kd estimation)
        fc.post = struct('e2', false, 'e2_obs', false, 'cal', true, 'cal_pre', false, 'cal_method', 'batch', 'cal_wind', 'filter', ...   % [-] NUMERIC: the drag calibration only (env_run.m:113-116), no law, no gust update, no noise awareness (wpn_simulate.m:3107, 3118)
            'gust_update', false, 'noise_adapt', false);
        fc.akf_mem = 1;             % [-] NUMERIC: memory scale of AKF_MEMORY (stage RN rev. 7); 1 = the published settings
        if any(strcmp(name, {'iaer100', 'iaert100'}))
            % S6 W1 (S6_criteria.md Section 1; decisions.md 2026-12-13): the journal window N = 100 = 5 x the dissertation's 20 epochs / 20 s
            % (akf_memory(akf_params(), 5): iae_N 100, iae_T 100); P3N_FLYER_MAKE builds the settings from the base name (iaer / iaert)
            fc.akf_mem = 5;         % [-] SOURCE: Mohamed & Schwarz, J. Geodesy 73 (1999) p. 200, N = 100 epochs; 100 / 20 (akf_params.m:7)
        end
    case {'e2cm2', 'e0cm2', 'iaer2', 'iaert2', 'iaer1002', 'iaert1002', 'vb2', 'vbt2'}
        % E2 v2 base (director 2026-12-14; PX4 diagnosis on 120 dev logs: the e3x base fuses the GNSS position only, its velocity at the loss
        % 0.57 m/s against PX4's 0.12 m/s): the configuration of the flyer without the suffix 2 plus the GNSS velocity measurement
        % (E3X_STEP_V2 / AKF3_STEP_V2) in the filter. The SAME base for E2 and every competitor, so any E2 lead comes from the wind law, not the base.
        % Everything else (path, em, post, akf_mem) is the base flyer's, so the L27 re-made samples of E3G_POST stay active for e2cm2.
        fc = p3n_flyers(name(1:end - 1), p, p3);    % [-] NUMERIC: the base flyer's configuration (suffix 2 dropped)
        fc.vel = true;              % [-] NUMERIC: fuse the GNSS velocity (noise from sacc, P3N_FLYER_MAKE)
    case {'e2cm3', 'e0cm3'}
        % E2 v3 (director 2026-12-14, L28 fix): the v2 base flyer (e2cm2 / e0cm2: GNSS velocity fused) with the sensor-only body z airspeed in E2's
        % observed wind (E3_VBZ_FIXED) and the known tilt-dependent noise of the leaked vertical wind in the law fit (E2_WIND_LAW_V3). e0cm3 = e2cm3
        % without the law applied (e2_apply false, as e0cm), the same in everything else. The MIL ratio sigma_w / sigma_u is set by P3N_FLYER_MAKE.
        fc = p3n_flyers([name(1:end - 1) '2'], p, p3);  % [-] NUMERIC: the v2 base flyer's configuration (e2cm2 / e0cm2)
        fc.post.e2_v3 = true;       % [-] NUMERIC: E3G_POST's v3 branch on (no other flyer has the field)
        fc.post.v3_iter = 6;        % [-] NUMERIC: rounds of the fixed point of vbz, the 4-6 the diagnosis used (diag2 ana3.m: 6)
        fc.post.v3_tol = 1e-3;      % [m/s] NUMERIC: the fixed point stops when the change of vbz is below this (1 mm/s, far below the 0.2-0.7 m/s observation error)
        fc.post.v3_shape = true;    % [-] NUMERIC: the known noise has the structure function of a Gauss-Markov process of T_w = L_w / V (director 2026-12-14; white over-subtracts at the short lags, test_e3g_v3 LAW)
        fc.post.v3_Vmin = 2;        % [m/s] NUMERIC: floor of the mean airspeed in T_w = L_w / V (no division blow-up); below the 4.2 m/s lowest body airspeed seen on the dev calibration windows
    case {'e2cm5', 'e0cm5'}
        % E2 v5 (user 2026-12-21: "Thu kien truc nen moi e2"; analysis/staged/env/E2v5_design.md): the v3 flyer (e2cm3 / e0cm3) on a STRAPDOWN base: the velocity is predicted
        % from the accelerometer (E5X_STEP), the drag enters only as the measurement, the wind states and the in-flight law (E3G_POST) are the v3 ones. e0cm5 = e2cm5
        % without the law applied (e2_apply false, as e0cm3): the ablation. Everything else is the v3 configuration.
        fc = p3n_flyers([name(1:end - 1) '3'], p, p3);  % [-] NUMERIC: the v3 flyer's configuration (e2cm3 / e0cm3)
        fc.strap = true;            % [-] NUMERIC: strapdown prediction (P3N_FLYER_MAKE sets em.strapdown, P3N_FLYER_STEP runs E5X_STEP); otherwise only the *5 competitors below have the field
    case {'iaer5', 'iaert5', 'iaer1005', 'iaert1005', 'vb5', 'vbt5'}
        % the competitors on E2 v5's base (user 2026-12-22; analysis/staged/env/AKF5_design.md): the v2 competitor (GNSS velocity fused, its published adaptive block on R,
        % the batch drag fit, kd a consider state) with the strapdown prediction of e2cm5 (AKF5_STEP). Same base for E2 and every IAE / VB flyer, so a lead of e2cm5
        % over them does not come from the prediction. Not given, as before (decision 2026-12-01): E2's law, noise awareness, wide figure-eight and whole-series fit.
        fc = p3n_flyers([name(1:end - 1) '2'], p, p3);  % [-] NUMERIC: the v2 competitor's configuration (iaer2 ... vbt2)
        fc.strap = true;            % [-] NUMERIC: strapdown prediction (P3N_FLYER_MAKE sets em.strapdown, P3N_FLYER_STEP runs AKF5_STEP)
    case {'crc5', 'crc5n'}
        % the quadrotor vehicle-dynamics-model navigation of P. Crocoll (diss. KIT 2015, ch. 6; Crocoll et al., NAVIGATION 61(4) 2014) on E2 v5's base: the recommended "horizontal drag
        % model" (Sec. 6.4.1.3): QUADRATIC drag, k_fx and k_fy constant states estimated inside the filter from take-off on (eq. 6.84, 6.87), no rotor speeds, wind static + first-order
        % Gauss-Markov (Sec. 6.5.1). No batch fit: the 4 figure-eight loops are the manoeuvres his method learns from. crc5n: + the noise awareness of E2 (E3G_PRE), because
        % Sec. 6.3.4.1 demands that vibration be treated. No E2 law in either.
        fc.kind = 'e3x';            % [-] NUMERIC: the e3x core, strapdown step (E5X_STEP)
        fc.path = 'ours';           % [-] NUMERIC: n3.mis.ours: speeds along body x AND y, which Sec. 6.4.1.4 asks for
        fc.em = struct('kd_meas', 'schmidt');   % [-] NUMERIC: the drag columns stay in H (needed by E5X_KD_FREE)
        fc.post = struct('e2', false, 'e2_obs', false, 'cal', false, 'cal_pre', false, 'gust_update', false, 'noise_adapt', strcmp(name, 'crc5n'));   % [-] NUMERIC: no law, no batch fit
        fc.vel = true;              % [-] NUMERIC: the GNSS velocity fused, as every flyer of the strapdown base
        fc.strap = true;            % [-] NUMERIC: strapdown prediction; with the drag as a measurement it holds the information of the source's Unified Model (Sec. 6.2, 6.3.2)
        fc.kd_sig0 = 1;             % [-] RANGE: broad prior of the drag scale. The source's 0.10 (+-30 %, 3 sigma, Sec. 6.5.3) is for values from an earlier flight, which does not exist here: the first value is Chen & Bai's quadratic law with a +-15 % draw, and at 4-5 m/s of airspeed a mostly linear law of the range n3.truth_drag.range is worth 1.5-2.9 of it
    case 'crc5x'
        % the strongest Crocoll this project can build: e0cm5 (whole-series fit of a linear, quadratic or mixed drag law, noise awareness; no E2 law) with the drag scale an estimated
        % state from take-off on; at the fit it restarts at 1 with the fit's own uncertainty (E3G_CAL_APPLY) and stays estimated, in the outage too
        fc = p3n_flyers('e0cm5', p, p3);    % [-] NUMERIC: E2 v5 without its law
        fc.em.kd_meas = 'schmidt';  % [-] NUMERIC: the drag columns stay in H (needed by E5X_KD_FREE)
        fc.kd_sig0 = 1;             % [-] RANGE: prior before the fit, as crc5
    case {'e2oi3', 'e2of3', 'e2oi5', 'e2of5', 'e2oxoff5', 'e2oxw25', 'e2oxw35'}
        % stage C0 (analysis/staged/env/C0_criteria.md Section 2; ticket C0-1): the 3D oracle flyers, for the oracle-based performance
        % bound only (never an estimator, never exported as a flyer for the maps or C1). e2oi3 (O-init) = e2cm + ONE labelled truth read at the
        % first filter step with the GNSS fix missing after the final-pass entry: position, velocity, attitude, gyro and accelerometer bias, the
        % truth's 10 s low-pass wind (3 axes, gust slot 0) and the truth drag law, each with the covariance it implies; nothing is read after.
        % e2of3 (O-full) = e2oi3 + the truth wind written into the filter at every step of that outage. The truth reaches only
        % estimator/e3o_*.m, through P3N_ADVANCE's separate argument of P3N_FLYER_STEP (never through fc); fc.oracle holds settings only.
        % e2oi5 / e2of5: the same with e2cm5 (strapdown base, E5X_STEP) as the flyer that is given the truth: the bound of the CURRENT estimator.
        obase = 'e2cm';                     % [-] NUMERIC: the e2cm configuration (path 'ours', E2 law on, same calibration), C0_criteria Section 2
        if name(end) == '5'
            obase = 'e2cm5';                % [-] NUMERIC: the e2cm5 configuration, C0_criteria Section 7
        end
        fc = p3n_flyers(obase, p, p3);      % [-] NUMERIC: the base flyer's configuration
        fc.kind = 'e3o';                    % [-] NUMERIC: the base flyer's core with the oracle block (E3O_STEP)
        fc.oracle.wfull = strcmp(name(1:4), 'e2of');    % [-] NUMERIC: true = O-full (future wind written at every outage step), false = O-init
        fc.oracle.T_lp = 10;                % [s] SOURCE: C0_criteria.md Section 2 / OB: the truth's 10 s low-pass wind (wpn_simulate.m:1745-1760)
        fc.oracle.p_pos = 1e-4;             % [m^2] NUMERIC: position floor, 1 cm: keeps P positive definite, below every position sensor noise (GIẢ THUYẾT, engineer's choice, C0_criteria Section 2)
        fc.oracle.p_vel = 1e-4;             % [m^2/s^2] NUMERIC: velocity floor, as the wind floor of OB (wpn_simulate.m oracle_p0)
        fc.oracle.p_att = 1e-8;             % [rad^2] NUMERIC: attitude floor of OB (wpn_simulate.m oracle_pt)
        fc.oracle.p_ba = 1e-6;              % [m^2/s^4] NUMERIC: accelerometer bias floor of OB (wpn_simulate.m oracle_pb)
        fc.oracle.p_bg = 1e-10;             % [rad^2/s^2] NUMERIC: gyro bias floor, (1e-5 rad/s)^2, the gyro analogue of OB's accelerometer floor (GIẢ THUYẾT, engineer's choice)
        fc.oracle.p_wind = 1e-4;            % [m^2/s^2] NUMERIC: mean-wind floor of OB (wpn_simulate.m oracle_p0); also the floor of every slot written by O-full
        fc.oracle.gust_now = strcmp(obase, 'e2cm5');  % [-] NUMERIC: true = the gust slot gets the truth wind of the instant minus the low-pass (variance p_wind), so the TOTAL wind at the loss is known (user 2026-12-14: "gio hien tai"); false (e2oi3 / e2of3, as OB): gust slot 0
        switch name                         % C0_criteria.md Section 9 (user 2026-12-22): O-init with one repair setting for the outage; e2oi5 has none of the two fields
            case 'e2oxoff5'
                fc.oracle.r_drag = 1e6;     % [m^2/s^4] NUMERIC: variance of the drag measurement after the read: switched off
            case 'e2oxw25'
                fc.oracle.w_scale = 2;      % [-] RANGE: factor on the flight's own wind noise sig_h, q_wbar after the read (family 1, 2, 3)
            case 'e2oxw35'
                fc.oracle.w_scale = 3;      % [-] RANGE: as above
        end
        fc.oracle.p_kd = 1e-6;              % [-] NUMERIC: relative variance of the drag-scale states once the truth law is written (0.1 % sigma)
    case {'e0p', 'e0p_def'}
        % the PX4 EKF2 v1.15.4-class competitor (ticket T-e0p1, E0P_spec.md Section 14 Q-2): e0p = the judged variant, drag fusion ON with
        % BCOEF = 0.5 rho m / D2 and MCOEF = D1 / m of the estimator's nominal law (spec Section 6; GIẢ THUYẾT for T-C's calibrated
        % coefficients: the in-flight fit of the calibration window is not used by e3p); e0p_def = the shipped default (drag off), logged only
        fc.kind = 'e3p';            % [-] NUMERIC: the PX4 EKF2-class filter
        fc.path = 'nm';             % [-] NUMERIC: the NM mission's own figure-eight (every NM-path competitor)
        if strcmp(name, 'e0p')
            fc.n3p_over = struct('drag_ctrl', 1, 'bcoef_from_dm', true, 'mcoef', 0, 'cal', true);   % [-] NUMERIC: drag fusion on, coefficients from the nominal drag law (D1 = 0 so MCOEF 0) until the in-flight calibration (E3P_CAL, E3P_CAL_MAP; cal.ok = 0 keeps them)
        else
            fc.n3p_over = struct('drag_ctrl', 0);   % [-] NUMERIC: the shipped defaults (EKF2_DRAG_CTRL 0, BCOEF 100, MCOEF 0.15)
        end
    otherwise
        error('p3n_flyers:name', 'unknown flyer configuration "%s"', name);
end
fc.name = name;                     % [-] NUMERIC: label
end

function fc = fair_variant(base, key, p, p3)
% the variants of the run fc (FC_criteria.md Section 2): one change to an existing flyer, which itself stays as it is
iv = {'iaer5', 'iaert5', 'iaer1005', 'iaert1005', 'vb5', 'vbt5'};
switch key
    case {'q05', 'q10', 'med', 'pool'}
        ok = any(strcmp(base, [{'e0cm5'}, iv])) || (strcmp(key, 'pool') && any(strcmp(base, {'crc5n', 'crc5x'})));    % never e2cm5 (it identifies its law) and never an oracle
    case 'our'
        ok = any(strcmp(base, iv));
    case {'cm', 'hd'}
        ok = strcmp(base, 'e0p_def');
end
if ~ok
    error('p3n_flyers:name', 'no variant "%s" of the flyer "%s"', key, base);
end
fc = p3n_flyers(base, p, p3);
fc.base = base;                     % [-] NUMERIC: label, the name the adaptive block's settings are read from (P3N_FLYER_MAKE)
switch key
    case 'our'
        fc.path = 'ours';           % [-] NUMERIC: n3.mis.ours, the calibration figure-eight of e2cm5 / e0cm5; the batch drag fit stays
    case 'cm'
        fc.mag_clean = true;        % [-] NUMERIC: P3N_SETUP: this flyer's magnetometer without soft iron and motor-current field (the other flyers get a heading with white noise only)
    case 'hd'
        fc.n3p_over.head_fuse = true;   % [-] NUMERIC: E3P_MODEL: the heading sample is fused (E3P_STEP block 1), the magnetometer and the declination are not
    otherwise
        fc.wlaw = p3n_wlaw(key);
end
end

function fc = pass_variant(base, key, p, p3)
% the flyers of the stage SPEED: any real flyer with its final pass at another speed; the estimator's configuration is untouched
fc = p3n_flyers(base, p, p3);
if strcmp(fc.kind, 'e3o') || isfield(fc, 'pass')
    error('p3n_flyers:name', 'no speed variant of the flyer "%s"', base);
end
if ~isfield(fc, 'base')
    fc.base = base;                 % [-] NUMERIC: label, the name the adaptive block's settings are read from (P3N_FLYER_MAKE)
end
fc.pass = struct('v', str2double(key), 'auto', strcmp(key, 'a'));    % [m/s] NUMERIC: the speed in the flyer's name (a grid value of n3.pass, checked by P3N_SETUP); NaN: its own choice
end
