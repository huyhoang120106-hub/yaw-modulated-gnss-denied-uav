function [x, P, nis] = env_ekf_step_nn(x, P, gyro, acc, zm, zg, em, o)
%ENV_EKF_STEP_NN E0 step with the stage ENV0b hybrid drag model (analysis/staged/env/ENV0b_criteria.md).
%   As WPS_EKF_STEP_AUG (same states, noise and updates), with the drag specific force
%   f_d / m + r(vr) in the prediction and in the accelerometer model: r = ENV_NN_EVAL(o.nn, vr), the
%   learned residual at the body-frame air velocity vr, and its Jacobian added to the drag Jacobian.
%   With r = 0 the step equals WPS_EKF_STEP_AUG (tests/test_env_nn.m).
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
nv = sqrt(vr.'*vr);
fd = -(dm.d0 + dm.D1*vr + nv*(D2k*vr));
if nv > em.jac_floor
    A = -(dm.D1 + D2k*(nv*o.I2 + (vr*vr.')/nv));
else
    A = -dm.D1;
end
[rn, Jn] = env_nn_eval(o.nn, vr);  % stage ENV0b: learned drag residual (hybrid model)
fd = fd + m*rn;
A = A + m*Jn;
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
nv = sqrt(vr.'*vr);
fd = -(dm.d0 + dm.D1*vr + nv*(D2k*vr));
if nv > em.jac_floor
    A = -(dm.D1 + D2k*(nv*o.I2 + (vr*vr.')/nv));
else
    A = -dm.D1;
end
[rn, Jn] = env_nn_eval(o.nn, vr);  % stage ENV0b: learned drag residual (hybrid model)
fd = fd + m*rn;
A = A + m*Jn;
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
