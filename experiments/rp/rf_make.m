function F = rf_make(name, b, d, veh)
%RF_MAKE One filter of S8 at the start of a recorded flight. Same function, same settings (P3N_FLYER_MAKE); what S8's hover start and calibration loops gave comes from the log instead,
%   the same for every filter: start attitude and velocity, and VEH, the vehicle layer (RF_VEHICLE; [] = none).
%   The estimator's own model-error draws of the simulation (fc.u_drag, fc.u_gust) are 0: a real vehicle brings its own errors.
cfg = name;
if strcmp(name, 'e0cm5_dev')
    cfg = 'e0cm5_pool';
end
fc = p3n_flyers(cfg, b.p, b.p3);
if strcmp(name, 'e0cm5_dev')
    fc.wlaw = b.r.law_dev;
end
fc.n3e = b.n3.e3x;
fc.n3p = b.n3.e3p;
fc.u_drag = zeros(3, 1);
fc.u_gust = zeros(2, 1);
fc.wbar_nom = b.n3.mis.nom_speed*[cos(b.n3.mis.nom_dir); sin(b.n3.mis.nom_dir); 0];
fc.sigma_nom = b.n3.mis.nom_sigma;
w = wpr_params(b.p);
fc.t_straight = -w.T_ramp;                          % the wind samples start 10 s after the start of the record (E1G_PARAMS t0)
R0 = quat2rot_hamilton(d.q(:, 1)/norm(d.q(:, 1)));
s0 = struct('t', 0, 'k', 0, 'gyro', d.gyro(:, 1), 'acc', mean(d.acc(:, 1:40), 2), 'head', atan2(R0(2, 1), R0(1, 1)), 'zb', d.zb(1), 'zg', zeros(3, 1), 'zv', []);
F = p3n_flyer_make(cfg, b.p, b.p3, b.c, fc, s0);
F.name = name;
ix = F.em.ix;
F.x(ix.nq) = d.q(:, 1)/norm(d.q(:, 1));
F.x(ix.nv) = d.zv(:, 1);
F.rf = struct('R', b.p3.mag.heading_noise^2, 'big', b.r.no_weight, 'hd', isfield(F.em, 'R_hd'), 'wait', false);     % the compass, for RF_STEP
if strcmp(F.kind, 'e3p')
    return;                                         % the PX4 port as shipped uses no drag
end
if strcmp(F.kind, 'akf3')                           % the compass gets an adaptive block of its own, like the barometer (RF_AKF_STEP)
    s = F.akf_set;
    A = akf3_init(s, diag(F.em.R_acc(:)), F.em.R_head, F.em.R_gnss, F.em.ix.n);
    F.A.am = A.am;
    F.A.h = A.b;
end
sh = numel(ix.nq) - numel(ix.th);
if isfinite(b.r.sig_ba)                             % the start setting of RF_criteria.md Section 10
    F.P(ix.ba, ix.ba) = b.r.sig_ba^2*eye(numel(ix.ba));
    F.P(ix.th(1:2), ix.th(1:2)) = b.r.sig_tilt^2*eye(2);
end
if ~isempty(veh)
    Pkd = F.P(ix.kd(1:2), ix.kd(1:2));
    [F.x, F.P, F.em] = e3g_cal_apply(F.x, F.P, F.em, veh.cal);
    F.em.dm.d0(1:2) = -F.em.m*veh.off;              % the constant body x, y specific force that is neither drag nor sensor bias
    if isfield(fc, 'kd_sig0')
        F.P(ix.kd(1:2), ix.kd(1:2)) = Pkd;          % Crocoll estimates the drag scale himself, from the fitted value on
    end
end
g = struct('va_iter', 20, 'va_rcond', 1e-12, 'va_tol', 1e-9, 'va_vmin', 1e-6, 'va_dqmin', 1e-9, 'v3_iter', 6, 'v3_tol', 1e-3);   % NUMERIC: as E1G_PARAMS / P3N_FLYERS
[va, vbz, wh] = e3_vbz_fixed(s0.acc(1:2), d.zv(:, 1), R0, F.em.dm, F.em.m, ones(3, 1), g); %#ok<ASGLU>
if all(isfinite(wh))
    F.x(ix.wbar + sh) = wh;                         % first wind: the GNSS velocity minus the air velocity of the first specific force (S8: from the hover)
end
end
