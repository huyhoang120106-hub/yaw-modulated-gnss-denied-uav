function [x, P, nis, xprior] = wps_ekf_step_fej(x, P, xfe, gyro, acc, zm, zg, em, o)
%WPS_EKF_STEP_FEJ First-estimate-Jacobian (FEJ) variant of E0-std (stage 5, method M0c).
%   [x, P, nis, xprior] = WPS_EKF_STEP_FEJ(x, P, xfe, gyro, acc, zm, zg, em, o): as
%   WPS_EKF_STEP_AUG (33 states, o = WPS_EKF_CONSTS_AUG, E0-std settings), except that the
%   propagation Jacobian Phi is evaluated at xfe, the first estimate of the current state (the
%   propagated prior of the previous step), instead of at the current posterior x. The state is
%   propagated from x as before; the measurement Jacobians are evaluated at the propagated
%   prior, which is already the first estimate of the new state. xprior = that propagated prior,
%   the xfe of the next step (initialise xfe = x). E0-std itself (WPS_EKF_STEP_AUG) is unchanged.
dt = em.dt;
g = em.g;
m = em.m;
dm = em.drag;
ground = false;
keep = [];
if isfield(o, 'keep')
    keep = o.keep;
end
% --- Jacobian at the first estimate xfe (FEJ) ------------------------------------
xj = xfe;
r = gyro(3) - xj(12);
c2 = xj(20:21);
wxy = gyro(1:2) - c2*r - xj(10:11);
cp = cos(xj(7));
sn = sin(xj(7));
R = [cp, -sn; sn, cp];
vr = R.'*(xj(3:4) - xj(13:14) - xj(15:16));
D2k = dm.D2.*[xj(22), xj(23)];
nv = sqrt(vr.'*vr);
fd = -(dm.d0 + dm.D1*vr + nv*(D2k*vr));
if nv > em.jac_floor
    A = -(dm.D1 + D2k*(nv*o.I2 + (vr*vr.')/nv));
else
    A = -dm.D1;
end
M = R*A*R.'/m;
RS = [R(:, 2), -R(:, 1)];
Phi = o.Phi0;
Phi(3:4, 3:4) = o.I2 + M*dt;
Phi(3:4, 7) = (R*([-fd(2); fd(1)] - A*[-vr(2); vr(1)])/m)*dt;
Phi(3:4, 13:16) = [-M, -M]*dt;
Phi(3:4, 22:23) = (R*(-nv*dm.D2.*[vr(1), vr(2)])/m)*dt;
Phi(5:6, 7) = (-R*wxy)*dt;
Phi(5:6, 10:12) = [-RS, RS*c2]*dt;
Phi(5:6, 20:21) = (-RS*r)*dt;
Phi(5:6, o.ix_sg) = -[RS(:, 1)*wxy(1), RS(:, 1)*wxy(2), RS(:, 2)*wxy(1), RS(:, 2)*wxy(2)]*dt;
Phi(7, 12) = (-(1 - xj(19)))*dt;
Phi(7, 19) = (-r)*dt;
% --- deterministic step from the posterior x (as WPS_EKF_STEP_AUG) ---------------
r = gyro(3) - x(12);
c2 = x(20:21);
wxy = gyro(1:2) - c2*r - x(10:11);
cp = cos(x(7));
sn = sin(x(7));
R = [cp, -sn; sn, cp];
vr = R.'*(x(3:4) - x(13:14) - x(15:16));
D2k = dm.D2.*[x(22), x(23)];
nv = sqrt(vr.'*vr);
fd = -(dm.d0 + dm.D1*vr + nv*(D2k*vr));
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
xprior = x;
% --- accelerometer and magnetometer (WPR_MEAS 'accmag') -------------------------
cp = cos(x(7));
sn = sin(x(7));
R = [cp, -sn; sn, cp];
vr = R.'*(x(3:4) - x(13:14) - x(15:16));
D2k = dm.D2.*[x(22), x(23)];
nv = sqrt(vr.'*vr);
fd = -(dm.d0 + dm.D1*vr + nv*(D2k*vr));
if nv > em.jac_floor
    A = -(dm.D1 + D2k*(nv*o.I2 + (vr*vr.')/nv));
else
    A = -dm.D1;
end
G = A*R.'/m;
H = o.Ham0;
H(1:2, [3 4 7 13 14 15 16 22 23]) = [G, -A*[-vr(2); vr(1)]/m, -G, -G, -nv*dm.D2.*[vr(1), vr(2)]/m];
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
    [x, P] = update(x, P, res, H, o.Ram, o.I23, keep);
end
nis = NaN;
if ~isempty(zg)
    rg = zg - x(1:2) - x(17:18);
    if nargout > 2
        nis = rg.'*((o.Hg*P*o.Hg.' + em.R_gnss)\rg);
    end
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
