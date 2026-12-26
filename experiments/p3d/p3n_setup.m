function [S, C] = p3n_setup(p, p3, mp, n3, seed, fname, seg, cfg)
%P3N_SETUP Initial state S and context C of one S5 3D flight (S5_design.md Sections 1, 5; ticket T-M).
%   [S, C] = P3N_SETUP(p, p3, mp, n3, seed, fname, seg, cfg)
%     p, p3, mp, n3   params (WPN_SK8PX4 'WORST', P3_SK8PX4, P3_MISSION_PARAMS, P3N_PARAMS)
%     fname   flyer configuration (P3N_FLYERS), [] in truth mode
%     seg     [] (Dryden wind from cfg.wind) or struct('Bk', load('data/s3_wind.mat'), 'sr', one row of P3N_SEG_TABLE):
%             the measured segment, 1:1 in time (P3N_WIND_SEG), with its vibration group (sr.vib)
%     cfg     options (all optional unless stated):
%       mode 'flyer' (default; the controller flies on the flyer's own estimate) | 'truth' (B3a: the controller sees the
%            truth, no flyer; for the parity test of the loop only, refused by P3N_RUN)
%       c   SK8_PX4_PARAMS (needed in flyer mode: the design signature has no c)
%       wind  struct mean (3 x 1), sigma_u: Dryden wind, when seg is empty;  wind_nom  struct mean, sigma: the nominal
%            wind given to the flyer (default: wpn_params nominal, n3.mis.nom_*)
%       truth_drag 'n3' (default: P3N_TRUTH_DRAG, tdb2a per seed) | 'mp' (mp.pl as is; for the parity with P3_MISSION)
%       mis_on (default true: the zone rule of the sensors is active), vib struct lib, sg, label (default from seg)
%       T_draw  seconds of noise and wind drawn (default p3.loss.range(2) + n3.mis.T_extra, as the 2D runs)
%       cond  a sensitivity condition of P3N_CONDITION ('imu' | 'mass' | 'drag'): the truth changes, no flyer is told (S78_criteria.md Section 17)
%       TEST ONLY (shorten a flight for the unit tests; never set in a judged run): t_loss, cal_sweep, pre_fig8,
%       traj (t_start, t_stop, amp overrides of the designed figure-eight), mis (overrides of n3.mis), pass (overrides of n3.pass), stop_after
%     S  truth x (17), f (specific force), Dryden state, sensor state Ss, flyer F, mission struct mis, 1 Hz trace tr
%     C  constants of the flight: p, p3, mp, n3, M (mission values), D (draws), pl (truth platform), pl_ctrl, W, ...
%   The estimator receives only sensor samples and n3.e3x (isolation as T-E): the flyer is built here from the first
%   sensor sample (hover at the reference start).
if nargin < 8 || isempty(cfg)
    cfg = struct();
end
root = fileparts(fileparts(fileparts(mfilename('fullpath'))));
mode = pick(cfg, 'mode', 'flyer');
flyer = strcmp(mode, 'flyer');
dt = 1/p.imu.rate;
h = mp.h;
ns = round(dt/h);
h = dt/ns;
M = n3.mis;
M.test_edge_shift = [];
M.f8_amp = [];
if isfield(cfg, 'mis')
    fn = fieldnames(cfg.mis);
    for i = 1:numel(fn)
        M.(fn{i}) = cfg.mis.(fn{i});
    end
end
% --- draws (CLAUDE.md rule 4): every B3 stream unchanged, S5's on seed + n3.stream_offset
T_draw = pick(cfg, 'T_draw', p3.loss.range(2) + M.T_extra);
pt = p;                                     % the parameters of the TRUE sensors: p itself, except in a sensitivity condition
kc = [];
if isfield(cfg, 'cond')
    kc = p3n_condition(cfg.cond, p);        % S78_criteria.md Section 17: truth side only; the flyer and the controller keep p and mp.pl
    pt.imu = kc.imu;
end
D = p3n_draw_run(pt, p3, n3, seed, T_draw);
if isfield(cfg, 't_loss')
    D.t_loss = cfg.t_loss;                  % TEST ONLY
end
% --- truth platform: the flyer never sees pl; the controller gets the nominal platform (mass, inertia)
n3t = n3;                                   % read by the truth drag only
if ~isempty(kc) && ~isempty(kc.drag_case)
    n3t.truth_drag.case = kc.drag_case;
end
if strcmp(pick(cfg, 'truth_drag', 'n3'), 'mp')
    pl = mp.pl;
else
    pl = p3n_truth_drag(mp.pl, D.u_td, n3t);
end
if ~isempty(kc)
    pl.m = pl.m*kc.mass;
end
% --- path: the designed figure-eight q0, the pre-loss path q (B3: with the figure-eight, 2D NM: hover then straight)
q0 = p.proto2d;
if isfield(cfg, 'traj')
    fn = fieldnames(cfg.traj);
    for i = 1:numel(fn)
        q0.traj.(fn{i}) = cfg.traj.(fn{i});
    end
end
w = wpr_params(p);
w.V = mp.v;
w.t_straight = q0.traj.t_stop;
q = q0;
if ~pick(cfg, 'pre_fig8', M.pre_fig8)
    q.traj.amp = 0;
    q.traj.yaw_amp = 0;
end
ncal = pick(cfg, 'cal_sweep', mp.cal_sweep);
pre = struct('q', q, 'w', w, 'yaw_amp', p.yaw.amp, 'yaw_rate', p.yaw.rate, ...
    't_sweep_end', q.traj.t_start + ncal*4*p.yaw.amp/p.yaw.rate);
% --- wind
if isempty(seg)
    assert(isfield(cfg, 'wind'), 'p3n_setup:wind', 'a Dryden flight needs cfg.wind (mean, sigma_u)');
    W = [];
    wm = cfg.wind.mean(:);
    sig_u = cfg.wind.sigma_u;
    wd = p3.wind;
    rw = wd.sigma_w/wd.sigma_u;             % MIL ratio sigma_w / sigma_u at the altitude (P3_WIND_CASE)
    wd.sigma_w = sig_u*rw;
    gust_on = sig_u > 0;
    w_init = wm;
else
    W = p3n_wind_seg(seg.Bk, seg.sr, T_draw, p3, n3);
    wm = [mean(W.wh, 2); 0];
    sig_u = seg.sr.sigma_u;
    wd = p3.wind;
    wd.sigma_w = W.sigma_w;
    gust_on = strcmp(W.vert, 'dryden') && sig_u > 0;
    w_init = p3n_wind_at(W, 0);
end
wd.sigma_u = sig_u;
wd.sigma_v = sig_u;
% --- context
C = struct('p', p, 'p3', p3, 'mp', mp, 'n3', n3, 'M', M, 'D', D, 'pl', pl, 'pl_ctrl', mp.pl, 'W', W, 'wm', wm, ...
    'wd', wd, 'Rw', dryden3_frame(wm), 'gust_on', gust_on, 'dt', dt, 'h', h, 'ns', ns, 'mode', mode, ...
    'n_log', round(mp.log_dt/dt), 'alt', mp.alt, 'psi0', q0.psi0, 'pre', pre, 'stop_after', pick(cfg, 'stop_after', ''));
C.nk_draw = round(D.T/dt);
C.k_loss = round(D.t_loss/dt);
C.k_det = ceil(C.k_loss/round(p.imu.rate/p3.gnss.rate))*round(p.imu.rate/p3.gnss.rate);
C.mis = struct('v', mp.v, 'T_ramp', w.T_ramp, 'T_rev', M.rev_factor*w.T_ramp, 'T8', q0.traj.t_stop - q0.traj.t_start, ...
    'k_hor', round(M.horizon/dt));
C.mis_on = pick(cfg, 'mis_on', true);
C.stop_after = pick(cfg, 'stop_after', '');
C.f8_designed = struct('amp', q0.traj.amp, 'yaw', [q0.traj.yaw_amp, q0.traj.yaw_cycles]);
% --- the flyer's mission configuration (path 'nm' or 'ours')
fc = struct('path', 'nm');
if flyer
    fc = p3n_flyers(fname, p, p3);
end
C.pass = [];                               % stage SPEED: the speed of the final pass, only for the flyers '<base>_v..' (P3N_FLYERS); [] = the mission speed, nothing changes
if isfield(fc, 'pass')
    C.pass = n3.pass;
    C.pass.v = fc.pass.v;
    C.pass.auto = fc.pass.auto;
    assert(C.pass.auto || any(C.pass.v == C.pass.grid), 'p3n_setup:pass', 'the pass speed %g m/s is not on the grid of n3.pass', C.pass.v);
    if isfield(cfg, 'pass')
        fn = fieldnames(cfg.pass);          % TEST ONLY
        for i = 1:numel(fn)
            C.pass.(fn{i}) = cfg.pass.(fn{i});
        end
    end
end
C.oracle = isfield(fc, 'oracle');          % stage C0: the oracle flyers (kind e3o) get the harness's truth read P3N_ORC; no real flyer's configuration has the field
C.nlp = 0;
if C.oracle
    C.nlp = round(fc.oracle.T_lp/dt);       % steps of the truth's low-pass wind of the oracle
end
C.f8 = struct('amp', q0.traj.amp, 'yaw', [], 'cal_all', false);
if strcmp(fc.path, 'ours')
    C.f8.amp = M.ours.f8_amp;
    if M.ours.f8_yaw
        C.f8.yaw = C.f8_designed.yaw;
    end
    C.f8.cal_all = M.ours.cal_all;
end
if ~isempty(M.f8_amp)
    C.f8.amp = M.f8_amp;                    % TEST ONLY
end
% --- sensors: vibration group of the segment, state at k = 0
vib = pick(cfg, 'vib', []);
if isempty(vib) && ~isempty(seg)
    [lib, sg] = p3n_vib_lib(root, n3);
    vib = struct('lib', {lib}, 'sg', sg, 'label', seg.sr.vib);
end
C.sc = struct('p', pt, 'p3', p3, 'n3', n3, 'mis_on', C.mis_on, 'vib', vib, 'pl', pl);
if isfield(fc, 'mag_clean') && fc.mag_clean
    C.sc.mag_clean = true;                  % run fc, flyer e0p_def_cm only: magnetometer without soft iron and motor-current field (FC_criteria.md Section 2)
end
[~, Ss] = p3n_sensors([], [], [], 0, D, C.sc);
% --- initial truth state: hover trim in the wind at the reference start (as P3_MISSION)
mis0 = struct('t_sw', Inf, 'seg', zeros(0, 5), 'f8', [], 'f8_yaw', [], 'yaw_turn', [], 's_e', NaN, 'stop', '', ...
    'result', '', 'out_seen', false, 'turned', false, 'k_hor', Inf);
r0 = p3n_ref(0, mis0, C);
x = p3_trim(pl, p.g, w_init, r0.psi);
x(1:3) = r0.p;
[~, f0] = p3_deriv(x, x(14:17), w_init, pl, p.g);
S = struct('k', 0, 'x', x, 'f', f0, 'xg', zeros(5, 1), 'Vd', NaN, 'Dd', [], 'kg', 0, 'wg', zeros(3, 1), ...
    'wtot', w_init(:), 'Ss', Ss, 'F', [], 'mis', mis0, 'nsat', 0, 'ncl', 0, 'ntr', 0, 'out', false);
S.k_entry = Inf;                            % stage C0: the step the final pass was entered (the mission sets it); Inf until then. Read only by P3N_ORC
S.whist = zeros(3, C.nlp);                  % stage C0: the truth wind of the last C.nlp steps (a ring buffer; empty for a real flyer)
S.nwh = 0;
% --- the flyer, from the first sensor sample (hover, no noise on the accelerometer, as P3_MISSION)
if flyer
    ie = D.ie;
    R0 = quat2rot_hamilton(x(7:10));
    sens0 = struct('t', 0, 'k', 0, 'gyro', zeros(3, 1), 'acc', f0 + ie.Sa*f0 + ie.ba0, ...
        'head', atan2(R0(2, 1), R0(1, 1)) + p3.mag.heading_noise*D.Nh(1), ...
        'zb', -x(3) + Ss.b_bar + Ss.s_bar*D.Nbaro(1), 'zg', x(1:3) + Ss.beta + Ss.gw.*D.Ngw(:, 1), 'zv', []);
    if isfield(cfg, 'wind_nom')
        wnom = cfg.wind_nom.mean(:);
        snom = cfg.wind_nom.sigma;
    else
        wnom = M.nom_speed*[cos(M.nom_dir); sin(M.nom_dir); 0];
        snom = M.nom_sigma;
    end
    fc.n3e = n3.e3x;
    fc.n3p = n3.e3p;                       % the e3p kind's settings (T-e0p1); the estimator never gets the rest of n3
    fc.u_drag = D.u_drag;
    fc.u_gust = D.u_gust;
    fc.wbar_nom = wnom;
    fc.sigma_nom = snom;
    fc.t_straight = w.t_straight;          % the end of the straight leg of this flight (its trajectory), for the E2 post block's window start
    S.F = p3n_flyer_make(fname, p, p3, cfg.c, fc, sens0);
end
S.L = p3n_log([], [], C, 'init');          % the 1 Hz env log of ticket T-L (flyer mode)
% --- 1 Hz trace of the flight (the full log of ticket T-L is built on top)
nt = ceil(T_draw/mp.log_dt) + 1;
S.tr = struct('t', zeros(1, nt), 'p', zeros(3, nt), 'v', zeros(3, nt), 'tilt', zeros(1, nt), 'wind', zeros(3, nt), ...
    'p_ref', zeros(3, nt), 'pf', NaN(3, nt), 'vf', NaN(3, nt));
end

function v = pick(s, name, default)
if isfield(s, name)
    v = s.(name);
else
    v = default;
end
end
