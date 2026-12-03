function [x, P, nis, dg, tr] = wps_ekf_step_aug(x, P, gyro, acc, zm, zg, em, o)
%WPS_EKF_STEP_AUG One step of E0 with the stage 1b states (33 states; analysis/staged/stage1b.md).
%   As WPS_EKF_STEP (heading magnetometer, flight; no ground mode, no o.qc) for states 1:23,
%   with o = WPS_EKF_CONSTS_AUG(em, o, a) and:
%     24:25 coloured accelerometer-model error e_a (body x, y; Gauss-Markov, estimated): the
%           accelerometer prediction is f_d/m + b_a + e_a;
%     26:29 accelerometer scale / cross-axis S_a (consider, o.keep = 0): prediction adds
%           S_a f_d/m (zero at the estimate, Jacobian columns f_d/m);
%     30:33 gyro x / y scale / cross-axis S_g (consider): the x / y rates are
%           gyro - b - c r - S_g w, w the x / y rates (Jacobian columns into the tilt).
%   The 23-state part is the same code as WPS_EKF_STEP. Original help follows.
%
%WPS_EKF_STEP One step of E0 or A1 (23 states, WPR_INDEX) in one function (WP-S).
%   [x, P] = WPS_EKF_STEP(x, P, gyro, acc, zm, zg, em, o): the model of
%   WPR_EKF_STEP (E0) and of WPC_STEP with opt.no_c (A1), written out in one
%   function for speed (WPR_JAC, WPR_FX, WPR_MEAS inlined; equal to round-off,
%   tests/test_wps.m). acc (2x1) accelerometer x, y; zm the magnetometer: heading
%   (scalar) or, with o.mag3, the 3-axis reading (3x1); zg (2x1) GNSS or [].
%     o.qc    tilt process noise PSD per unit r^2 (A1: c.qc; E0: 0), added as
%             o.qc r^2 dt on each tilt axis, r = gyro z - b_gz
%     o.mag3  false: heading row h = psi, noise em.R_am(3, 3) (E0, A1 as before);
%             true: three rows h = MAG3_BODY(theta, psi, o.Bn), noise o.R_m3
%             (WP-S Part B, magnetometer ON), Jacobian by central differences
%             (step o.h_eps) in theta and psi
%   A1's c states are held by their zero covariance (WPC_INIT); no gain reaches them.
%   The constant parts (WPS_EKF_CONSTS) are computed here when o lacks them; pass
%   o = WPS_EKF_CONSTS(em, o) to compute them once per run.
%   ground (optional, default false; WP-S Part E): the vehicle stands on level
%   ground. Process: p and v held (contact), tilt and heading from the gyros as in
%   flight. Measurements: accelerometer h = b_a - g R' theta (leveling) instead of
%   the drag model, the magnetometer as in flight, and v = 0 with noise
%   o.zupt_sigma per axis (zero-velocity update).
%   o.keep (optional, WP-N): 23x1 of 0 / 1; the gain rows of the zeros are set to 0
%   (consider states: no measurement updates them; Joseph form keeps P exact).
%   nis (optional output, stage 1): normalized innovation squared of the GNSS update,
%   r' S^-1 r with S = Hg P Hg' + R_gnss at that update (NaN without GNSS); x, P unchanged.
dt = em.dt;
g = em.g;
m = em.m;
dm = em.drag;
ground = false;
keep = [];
if isfield(o, 'keep')
    keep = o.keep;
end
% --- Jacobian at the prior (WPR_JAC) and the deterministic step (WPR_FX) ------
r = gyro(3) - x(12);
c2 = x(20:21);
wxy = gyro(1:2) - c2*r - x(10:11);
cp = cos(x(7));
sn = sin(x(7));
R = [cp, -sn; sn, cp];
vr = R.'*(x(3:4) - x(13:14) - x(15:16));
D2k = dm.D2.*[x(22), x(23)];
D1k = dm.D1.*[x(22), x(23)];   % stage G3b: the drag scale also scales a calibrated linear term (E0: D1 = 0, unchanged)
nv = sqrt(vr.'*vr);
fd = -(dm.d0 + D1k*vr + nv*(D2k*vr));
if nv > em.jac_floor
    A = -(D1k + D2k*(nv*o.I2 + (vr*vr.')/nv));
else
    A = -D1k;
end
M = R*A*R.'/m;
RS = [R(:, 2), -R(:, 1)];
Phi = o.Phi0;
Phi(3:4, 3:4) = o.I2 + M*dt;
Phi(3:4, 7) = (R*([-fd(2); fd(1)] - A*[-vr(2); vr(1)])/m)*dt;
Phi(3:4, 13:16) = [-M, -M]*dt;
Phi(3:4, 22:23) = (R*(-(dm.D1 + nv*dm.D2).*[vr(1), vr(2)])/m)*dt;
kdp = '';                           % diagnosis only (KS anomaly): which drag-scale path is cut ('nodyn' / 'nomeas')
if isfield(o, 'e1') && isfield(o.e1, 'dbg_kdpath')
    kdp = o.e1.dbg_kdpath;
end
if strcmp(kdp, 'nodyn')
    Phi(3:4, 22:23) = 0;
end
Phi(5:6, 7) = (-R*wxy)*dt;
Phi(5:6, 10:12) = [-RS, RS*c2]*dt;
Phi(5:6, 20:21) = (-RS*r)*dt;
Phi(5:6, o.ix_sg) = -[RS(:, 1)*wxy(1), RS(:, 1)*wxy(2), RS(:, 2)*wxy(1), RS(:, 2)*wxy(2)]*dt;
Phi(7, 12) = (-(1 - x(19)))*dt;
Phi(7, 19) = (-r)*dt;
tr = NaN(13, 1);                   % stage DG trace (5th output): filled at the accelerometer update
Qv = 0;
sd = isfield(o, 'sd') && o.sd && ~ground;   % stage B2: strapdown velocity (EKF_SD_PREDICT); off: the drag model as before
if sd
    [ac, Phi, Qv] = ekf_sd_predict(x, Phi, acc, R, dt, g, o);
end
if ground
    Phi(1:4, :) = o.I23(1:4, :);
else
    if ~sd
        ac = g*x(5:6) + R*fd/m;
    end
    x(1:2) = x(1:2) + dt*x(3:4) + (0.5*dt^2)*ac;
    x(3:4) = x(3:4) + dt*ac;
end
x(5:6) = x(5:6) + dt*[-cp*wxy(2) - sn*wxy(1); -sn*wxy(2) + cp*wxy(1)];
x(7) = x(7) + dt*(1 - x(19))*r;
x(15:16) = em.gust_a*x(15:16);
x(17:18) = em.beta_a*x(17:18);
x(o.ix_ea) = o.ea_a*x(o.ix_ea);
P = Phi*P*Phi.' + o.Qd + Qv;
P = (P + P.')/2;
xp_dbg = x(13:16);                  % diagnosis only (4th output): the wind states after the prediction
pp_dbg = x(1:2);                    % diagnosis only (stage DX2 rev. 2): the position after the prediction
% --- accelerometer and magnetometer (WPR_MEAS 'accmag') -------------------------
cp = cos(x(7));
sn = sin(x(7));
R = [cp, -sn; sn, cp];
vr = R.'*(x(3:4) - x(13:14) - x(15:16));
D2k = dm.D2.*[x(22), x(23)];
D1k = dm.D1.*[x(22), x(23)];   % stage G3b: the drag scale also scales a calibrated linear term (E0: D1 = 0, unchanged)
nv = sqrt(vr.'*vr);
fd = -(dm.d0 + D1k*vr + nv*(D2k*vr));
if nv > em.jac_floor
    A = -(D1k + D2k*(nv*o.I2 + (vr*vr.')/nv));
else
    A = -D1k;
end
G = A*R.'/m;
H = o.Ham0;
H(1:2, [3 4 7 13 14 15 16 22 23]) = [G, -A*[-vr(2); vr(1)]/m, -G, -G, -(dm.D1 + nv*dm.D2).*[vr(1), vr(2)]/m];
fm = fd/m;
H(1:2, o.ix_sa) = [fm(1), fm(2), 0, 0; 0, 0, fm(1), fm(2)];
if strcmp(kdp, 'nomeas')
    H(1:2, 22:23) = 0;
end
Rm = o.Ram;
if isfield(o, 'e1') && isfield(o.e1, 'kd_meas') && strcmp(o.e1.kd_meas, 'inflate')
    % stage KM (analysis/staged/env/KM_criteria.md): the drag scale's uncertainty enters the accelerometer measurement as
    % noise, H_kd P_kd H_kd', instead of through its cross-covariance (the Schmidt channel), as PX4 folds the drag-model
    % error into EKF2_DRAG_NOISE; the dynamics path (Phi(3:4, 22:23)) is kept
    Hk = H(1:2, 22:23);
    Rm(1:2, 1:2) = Rm(1:2, 1:2) + Hk*P(22:23, 22:23)*Hk.';
    H(1:2, 22:23) = 0;
end
if o.mag3
    hm = mag3_body(x(5:6), x(7), o.Bn);
    e = o.h_eps;
    H(3:5, 5:7) = [mag3_body(x(5:6) + [e; 0], x(7), o.Bn) - mag3_body(x(5:6) - [e; 0], x(7), o.Bn), ...
        mag3_body(x(5:6) + [0; e], x(7), o.Bn) - mag3_body(x(5:6) - [0; e], x(7), o.Bn), ...
        mag3_body(x(5:6), x(7) + e, o.Bn) - mag3_body(x(5:6), x(7) - e, o.Bn)]/(2*e);
    res = [acc - (fd/m + x(8:9)); zm - hm];
else
    res = [acc - (fd/m + x(8:9) + x(o.ix_ea)); wrap_pi(zm - x(7))];
end
if ground
    % leveling and zero-velocity update replace the drag model
    H(1:2, :) = 0;
    H(1, 8) = 1;
    H(2, 9) = 1;
    H(1:2, 5:6) = -g*R.';
    H(1:2, 7) = -g*[-sn, cp; -cp, -sn]*x(5:6);
    nz = size(H, 1);
    H(nz + (1:2), 3:4) = o.I2;
    res(1:2) = acc - (x(8:9) - g*(R.'*x(5:6)));
    res(nz + (1:2)) = -x(3:4);
    [x, P] = update(x, P, res, H, blkdiag(o.Ram, o.zupt_sigma^2*o.I2), o.I23, keep);
else
    if nargout > 4
        % stage DG trace (diagnosis only): the accelerometer innovation's NIS, and the parts of the velocity and wind
        % updates that come through the drag-scale columns of P (the consider channel) against the whole update
        Sa = H*P*H.' + Rm;
        Kf = (P*H.')/Sa;
        Kc = (P(:, 22:23)*H(:, 22:23).')/Sa;
        if ~isempty(keep)
            Kf = Kf.*keep;
            Kc = Kc.*keep;
        end
        tr = [res(1:2).'*(Sa(1:2, 1:2)\res(1:2)); Kf(3:4, :)*res; Kc(3:4, :)*res; Kf(13:16, :)*res; Kc(13:16, :)*res];
    end
    [x, P] = update(x, P, res, H, Rm, o.I23, keep);
end
xa_dbg = x(13:16);                  % diagnosis only: after the accelerometer / magnetometer update
pa_dbg = x(1:2);
nis = NaN;
if ~isempty(zg)
    rg = zg - x(1:2) - x(17:18);
    if nargout > 2
        nis = rg.'*((o.Hg*P*o.Hg.' + em.R_gnss)\rg);
    end
    [x, P] = update(x, P, rg, o.Hg, em.R_gnss, o.I23, keep);
end
if nargout > 3
    dg = [xp_dbg; xa_dbg; x(13:16); pp_dbg; pa_dbg; x(1:2)];   % diagnosis only (KS anomaly; rows 13:18 stage DX2 rev. 2)
end
end

function [x, P] = update(x, P, r, H, Rm, I, keep)
% Kalman update in Joseph form (as WPR_EKF_STEP); keep: consider-state mask or [].
PHt = P*H.';
K = PHt/(H*PHt + Rm);
if ~isempty(keep)
    K = K.*keep;
end
x = x + K*r;
IKH = I - K*H;
P = IKH*P*IKH.' + K*Rm*K.';
P = (P + P.')/2;
end
