function [x, P] = env_ins_step(x, P, gyro, acc, zm, zg, em, o)
%ENV_INS_STEP One step of baseline A0 (stage ENV, analysis/PLAN_ENV.md): strapdown INS on E0's
%   33 states, no drag aiding. Same states, gyro model and magnetometer update as
%   WPS_EKF_STEP_AUG (heading row, o.mag3 false), but the horizontal acceleration is the
%   strapdown mechanization a = g theta + R (acc - b_a) instead of E0's drag model, and the
%   accelerometer is not a measurement. The velocity process noise adds the accelerometer white
%   noise o.q_ins [m^2/s^2 per step] = noise_density^2 dt per axis. Wind, drag-scale and model-error
%   states only propagate (they no longer enter the position). GNSS zg is used when given.
%   o = WPS_EKF_CONSTS_AUG(em, ...) plus o.q_ins; o.keep as in WPS_EKF_STEP_AUG.
dt = em.dt;
g = em.g;
keep = [];
if isfield(o, 'keep')
    keep = o.keep;
end
r = gyro(3) - x(12);
c2 = x(20:21);
wxy = gyro(1:2) - c2*r - x(10:11);
cp = cos(x(7));
sn = sin(x(7));
R = [cp, -sn; sn, cp];
fa = acc - x(8:9);                  % bias-corrected specific force, body x / y
RS = [R(:, 2), -R(:, 1)];
Phi = o.Phi0;                       % holds p wrt v and v wrt tilt (g)
Phi(3:4, 7) = (R*[-fa(2); fa(1)])*dt;
Phi(3:4, 8:9) = -R*dt;
Phi(5:6, 7) = (-R*wxy)*dt;
Phi(5:6, 10:12) = [-RS, RS*c2]*dt;
Phi(5:6, 20:21) = (-RS*r)*dt;
Phi(5:6, o.ix_sg) = -[RS(:, 1)*wxy(1), RS(:, 1)*wxy(2), RS(:, 2)*wxy(1), RS(:, 2)*wxy(2)]*dt;
Phi(7, 12) = (-(1 - x(19)))*dt;
Phi(7, 19) = (-r)*dt;
ac = g*x(5:6) + R*fa;
x(1:2) = x(1:2) + dt*x(3:4) + (0.5*dt^2)*ac;
x(3:4) = x(3:4) + dt*ac;
x(5:6) = x(5:6) + dt*[-cp*wxy(2) - sn*wxy(1); -sn*wxy(2) + cp*wxy(1)];
x(7) = x(7) + dt*(1 - x(19))*r;
x(15:16) = em.gust_a*x(15:16);
x(17:18) = em.beta_a*x(17:18);
x(o.ix_ea) = o.ea_a*x(o.ix_ea);
Q = o.Qd;
Q(3:4, 3:4) = Q(3:4, 3:4) + o.q_ins*eye(2);   % isotropic: R q I R' = q I
P = Phi*P*Phi.' + Q;
P = (P + P.')/2;
H = o.Ham0(3, :);
[x, P] = update(x, P, wrap_pi(zm - x(7)), H, o.Ram(3, 3), keep);
if ~isempty(zg)
    [x, P] = update(x, P, zg - x(1:2) - x(17:18), o.Hg, em.R_gnss, keep);
end
end

function [x, P] = update(x, P, r, H, Rm, keep)
% Kalman update in Joseph form (as WPS_EKF_STEP_AUG); keep: consider-state mask or [].
PHt = P*H.';
K = PHt/(H*PHt + Rm);
if ~isempty(keep)
    K = K.*keep;
end
x = x + K*r;
IKH = eye(numel(x)) - K*H;
P = IKH*P*IKH.' + K*Rm*K.';
P = (P + P.')/2;
end
