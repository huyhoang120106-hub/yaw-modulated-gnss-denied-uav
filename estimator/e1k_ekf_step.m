function [x, P] = e1k_ekf_step(x, P, gyro, acc, zm, zg, em, o, blk)
%E1K_EKF_STEP One step of E0-std (WPS_EKF_STEP_AUG, same model and Jacobians, heading magnetometer, flight)
%   with the accelerometer (drag) rows fused at the BLOCK rate (stage V3, estimator E1k;
%   analysis/staged/env/V3_criteria.md): real vibration is coloured (RV2), and fusing every 200 Hz sample as
%   white lets it into the states; the block mean over a fix block, with its measured variance, is nearly
%   white at that scale. blk = struct(ready, z, R): when blk.ready, the accelerometer rows use z = the block
%   mean of the accelerometer (2 x 1) and R = blk.R (2 x 2, the block-mean variance); otherwise only the
%   heading row is fused. acc is unused (kept for the same call signature). Nothing here reads the truth.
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
Phi(5:6, 7) = (-R*wxy)*dt;
Phi(5:6, 10:12) = [-RS, RS*c2]*dt;
Phi(5:6, 20:21) = (-RS*r)*dt;
Phi(5:6, o.ix_sg) = -[RS(:, 1)*wxy(1), RS(:, 1)*wxy(2), RS(:, 2)*wxy(1), RS(:, 2)*wxy(2)]*dt;
Phi(7, 12) = (-(1 - x(19)))*dt;
Phi(7, 19) = (-r)*dt;
if ground
    Phi(1:4, :) = o.I23(1:4, :);
else
    ac = g*x(5:6) + R*fd/m;
    x(1:2) = x(1:2) + dt*x(3:4) + (0.5*dt^2)*ac;
    x(3:4) = x(3:4) + dt*ac;
end
x(5:6) = x(5:6) + dt*[-cp*wxy(2) - sn*wxy(1); -sn*wxy(2) + cp*wxy(1)];
x(7) = x(7) + dt*(1 - x(19))*r;
x(15:16) = em.gust_a*x(15:16);
x(17:18) = em.beta_a*x(17:18);
x(o.ix_ea) = o.ea_a*x(o.ix_ea);
P = Phi*P*Phi.' + o.Qd;
P = (P + P.')/2;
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
if o.mag3
    hm = mag3_body(x(5:6), x(7), o.Bn);
    e = o.h_eps;
    H(3:5, 5:7) = [mag3_body(x(5:6) + [e; 0], x(7), o.Bn) - mag3_body(x(5:6) - [e; 0], x(7), o.Bn), ...
        mag3_body(x(5:6) + [0; e], x(7), o.Bn) - mag3_body(x(5:6) - [0; e], x(7), o.Bn), ...
        mag3_body(x(5:6), x(7) + e, o.Bn) - mag3_body(x(5:6), x(7) - e, o.Bn)]/(2*e);
    res = [acc - (fd/m + x(8:9)); zm - hm];
else
    res = [blk.z - (fd/m + x(8:9) + x(o.ix_ea)); wrap_pi(zm - x(7))];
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
elseif blk.ready
    Rm = o.Ram;
    Rm(1:2, 1:2) = blk.R;
    [x, P] = update(x, P, res, H, Rm, o.I23, keep);
else
    [x, P] = update(x, P, res(3), H(3, :), o.Ram(3, 3), o.I23, keep);   % heading only between block ends
end
if ~isempty(zg)
    rg = zg - x(1:2) - x(17:18);
    [x, P] = update(x, P, rg, o.Hg, em.R_gnss, o.I23, keep);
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
