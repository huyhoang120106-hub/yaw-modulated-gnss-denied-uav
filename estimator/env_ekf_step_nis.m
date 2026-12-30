function [x, P, nis, nis_a, ll] = env_ekf_step_nis(x, P, gyro, acc, zm, zg, em, o)
%ENV_EKF_STEP_NIS WPS_EKF_STEP_AUG plus the accelerometer NIS (stage ENV1b, member 'kdnis').
%   Same states, model and updates as WPS_EKF_STEP_AUG (x, P equal to round-off; tests/test_env_nis.m).
%   nis_a: r_a' S_a^-1 r_a of the horizontal accelerometer residual r_a before its update,
%   S_a = H_a P H_a' + R_a (2 dof; consistent mean 2). Heading magnetometer only (o.mag3 false).
%   ll (stage ENV1c, the gust-model bank 'kdgm'): Gaussian log-likelihood of this step's innovations,
%   -1/2 (r' S^-1 r + ln det S) of the accelerometer / heading update plus that of the GNSS update when
%   there is one (the constant -m/2 ln 2 pi, equal for every model, is left out).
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
    res = [acc - (fd/m + x(8:9) + x(o.ix_ea)); wrap_pi(zm - x(7))];
end
Ha = H(1:2, :);
nis_a = res(1:2).'*((Ha*P*Ha.' + o.Ram(1:2, 1:2))\res(1:2));
ll = 0;
if nargout > 4
    Sa = H*P*H.' + o.Ram;
    ll = -0.5*(res.'*(Sa\res) + log(det(Sa)));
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
        Sg = o.Hg*P*o.Hg.' + em.R_gnss;
        nis = rg.'*(Sg\rg);
        if nargout > 4
            ll = ll - 0.5*(nis + log(det(Sg)));
        end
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
