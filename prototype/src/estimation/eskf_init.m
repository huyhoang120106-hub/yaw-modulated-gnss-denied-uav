function est = eskf_init(P, X0)
%ESKF_INIT Error-state EKF for IMU-driven navigation with drag-aided wind estimation.
%   est = ESKF_INIT(P, X0) initialises the filter at the true initial state X0
%   (position, velocity, attitude) with the attitude offset P.est.init_att_err,
%   zero bias and zero wind estimates, and the prior std devs in P.est.sig0.
%
%   Nominal state est.x: p, v, R, bg, ba, w (horizontal wind, 2x1).

ix = eskf_index();
s0 = P.est.sig0;
dt = P.sim.dt;

x.p = X0.p;
x.v = X0.v;
x.R = X0.R*expm_so3(P.est.init_att_err);
x.bg = zeros(3, 1);
x.ba = zeros(3, 1);
x.w = zeros(2, 1);

sig = zeros(ix.n, 1);
sig(ix.p) = s0.pos;
sig(ix.v) = s0.vel;
sig(ix.th) = s0.att;
sig(ix.bg) = s0.bg;
sig(ix.ba) = s0.ba;
sig(ix.w) = s0.wind;

q = zeros(ix.n, 1);
q(ix.v) = P.imu.acc_noise^2*dt;
q(ix.th) = P.imu.gyro_noise^2*dt;
q(ix.bg) = P.imu.gyro_bias_rw^2*dt;
q(ix.ba) = P.imu.acc_bias_rw^2*dt;
q(ix.w) = P.est.wind_rw^2*dt;

est.x = x;
est.P = diag(sig.^2);
est.Qd = diag(q);
est.ix = ix;
est.g = P.g;
est.drag = P.est.drag;
end
