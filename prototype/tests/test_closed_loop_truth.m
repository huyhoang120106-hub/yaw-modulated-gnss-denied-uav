function test_closed_loop_truth()
%TEST_CLOSED_LOOP_TRUTH With the true state and true wind fed to the controller,
%   the vehicle tracks the figure-eight and the commanded heading closely.
%   (Without angular-acceleration feedforward the yaw-modulated flight in
%   5 m/s wind keeps a few centimetres of error, ~4 cm RMS.)
P = default_params();
P.wind.turbulence = false;
dt = P.sim.dt;
T = 25;
N = round(T/dt);
W = dryden_init(P.wind, dt);
pol = struct('type', 'sinusoid', 'psi0', 0, 'amp', 45*pi/180, 'period', 12);
ref = lemniscate_reference(0, P.traj);
X.p = ref.p;
X.v = zeros(3, 1);
X.R = eye(3);
X.omega = zeros(3, 1);
e_pos = zeros(1, N);
e_psi = zeros(1, N);
for k = 1:N
    t = (k-1)*dt;
    ref = lemniscate_reference(t, P.traj);
    [psi_d, psi_dot_d] = yaw_reference(t, ref, pol);
    xc = X;
    xc.wind = W.mean;
    [Tc, tau] = geometric_controller(xc, ref, psi_d, psi_dot_d, P);
    e_pos(k) = norm(X.p - ref.p);
    e = rot_to_euler(X.R);
    e_psi(k) = abs(wrap_to_pi(e(3) - psi_d));
    X = quad_step(X, Tc, tau, W.mean, P.quad, P.g, dt);
end
settled = (0:N-1)*dt > 8;
assert(max(e_pos(settled)) < 0.1, sprintf('position error %.3f m', max(e_pos(settled))));
assert(max(e_psi(settled)) < 3*pi/180, sprintf('heading error %.2f deg', max(e_psi(settled))*180/pi));
end
