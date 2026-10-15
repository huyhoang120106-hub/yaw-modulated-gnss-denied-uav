% TEST_BND Script-based matlab.unittest tests for WP1, breaking the tilt-wind null direction (analysis/bnd_*).
% Run: addpath('checks'); add_project_paths; runtests('tests/test_bnd.m')
% (GNU Octave: run('tests/test_bnd.m') after add_project_paths.)
% Each section is one test and uses only the variables defined above the first section.

root = add_project_paths();
p = params_default();
b = bnd_params(p);
m = bnd_model_params(p, b);
I = bnd_index();
% Short grid for the recursion tests: 6 s of GNSS, 6 s of outage.
bs = b;
bs.t_loss = 6;
bs.t_lead = 2;
bs.T_metric = 3;
bs.T_drift = [3 6];
bs.T_end = 6;
hov = struct('traj', 'hover', 'heading', 'fixed', 'T_sweep', 0, 'angle', 0);
% Hover nominal and its Jacobians on the short grid, shared by the sections below.
nom = bnd_nominal(p, bs, hov, m);
lin = bnd_linearize(nom, m, bs);

%% Settings cite a source; decision values as in decision_criterion.md
[untagged, n_values] = param_source_tags(fullfile(root, 'analysis', 'bnd_params.m'));
assert(isempty(untagged), strjoin(untagged, '; '));
assert(n_values >= 60);
assert(isequal(b.dwdt, [0.005 0.01 0.05]) && b.dwdt_decision == 0.01);
assert(b.tau_wd == 100 && isequal(b.tau_wd_sens, [30 300]));
assert(b.T_metric == 60 && isequal(b.T_drift, [60 120]));
assert(abs(b.class.strong - 3e-3) < 1e-15 && abs(b.class.useful - 10e-3) < 1e-15);
assert(b.feas.vert == 1 && abs(b.feas.bank - pi/6) < 1e-15 && b.feas.acc == 3);
assert(I.nx == 33 && I.ne == 32 && numel(I.names) == 32);
assert(isequal(I.x_noq, [1:6, 11:33]) && isequal(I.e_noth, [1:6, 10:32]));

%% Cases: every mechanism of the request is present once
C = bnd_cases(b);
nm = {C.name};
assert(numel(unique(nm)) == numel(nm));
need = {'A0', 'M1', 'M2-30', 'M2-60', 'M3-10', 'M3-20', 'M4-M1', 'M4-M3-10', 'M4-M3-20', ...
    'M5-0.5deg', 'M5-5deg', 'M5-0.5deg-cal', 'M5-5deg-cal', 'B-straight-nose', 'B-circle-fixed', ...
    'B-fig8-nose', 'B-aggressive-fixed', 'W1', 'W2-0.2', 'W2-0.5', 'W2-1', 'W3', ...
    'E-outback-nose', 'E-straight-nose', 'E-outback-fixed', 'E-straight-fixed'};
assert(all(ismember(need, nm)));
assert(all([C(strncmp(nm, 'W2', 2)).external]) && ~C(strcmp(nm, 'W1')).external);
assert(abs(bnd_outback_time(b) - (60 + pi*2)) < 1e-12);

%% Retraction: zero error is the identity; a small rotation turns the attitude in the world frame
x = zeros(I.nx, 1);
x(I.x.q) = [cos(0.3); 0.2; -0.1; sin(0.3)];
x(I.x.q) = x(I.x.q)/norm(x(I.x.q));
x(I.x.p) = [1; 2; -3];
assert(norm(bnd_retract(x, zeros(I.ne, 1), I) - x) == 0);
d = zeros(I.ne, 1);
d(I.e.th) = [0; 0; 0.1];
d(I.e.v) = [1; 0; 0];
xr = bnd_retract(x, d, I);
R0 = quat2rot_hamilton(x(I.x.q));
R1 = quat2rot_hamilton(xr(I.x.q));
Rz = [cos(0.1), -sin(0.1), 0; sin(0.1), cos(0.1), 0; 0, 0, 1];
assert(norm(R1 - Rz*R0) < 1e-14);
assert(norm(xr(I.x.v) - [1; 0; 0]) == 0);

%% Generalised trim: a = 0, v = 0 is the hover trim of OBS_TRIM_ATTITUDE; the trim meets v' = a
w = b.w_mean;
[R, T, res] = bnd_trim(m, zeros(3, 1), zeros(3, 1), w, 0.4, 1e-13, 200);
[R2, T2] = obs_trim_attitude(m, w, 0.4, 1e-13, 200);
assert(norm(R - R2) < 1e-12 && abs(T - T2) < 1e-10 && res < 1e-12);
a = [1.2; -0.7; 0];
v = [3; 1; 0];
[R, T, res] = bnd_trim(m, v, a, w, -1, 1e-13, 200);
fd = obs_drag(R, v - w, m);
assert(norm(m.g*[0; 0; 1] - (T/m.m)*R(:, 3) + R*fd/m.m - a) < 1e-10 && res < 1e-10);
assert(abs(atan2(R(2, 1), R(1, 1)) + 1) < 0.2);

%% Error-state Jacobians: magnetometer, barometer and GNSS rows have their analytic form
k = numel(nom.t);
u.T = nom.T(k);
u.omega_m = nom.omega(:, k) + [0.01; -0.02; 0.05];
xk = nom.x(:, k);
xk(I.x.bm) = [0.01; 0.02; -0.01];
[A, H] = bnd_lin(xk, u, m, {'mag', 'baro', 'gnss'}, b.jac_eps);
R = quat2rot_hamilton(xk(I.x.q));
Bx = [0, -b.B(3), b.B(2); b.B(3), 0, -b.B(1); -b.B(2), b.B(1), 0];
assert(norm(H(1:3, I.e.th) - R.'*Bx) < 1e-8);
assert(norm(H(1:3, I.e.bm) - eye(3)) < 1e-8);
assert(abs(H(4, I.e.p(3)) + 1) < 1e-8 && norm(H(4, [1:2, 4:end])) < 1e-8);
assert(norm(H(5:7, I.e.p) - eye(3)) < 1e-8 && norm(H(5:6, I.e.beta) - eye(2)) < 1e-8);
assert(norm(A(I.e.p, I.e.v) - eye(3)) < 1e-8 && norm(A(I.e.wm, I.e.wd) - eye(3)) < 1e-8);
assert(norm(A(I.e.th, I.e.bg) + R) < 1e-7);

%% Error-state Jacobian A predicts the nonlinear error growth (second order in the error)
% The transition matrix is built along the moving nominal (A at the midpoint of each step).
k = numel(nom.t);
u.T = 1.03*nom.T(k);
u.omega_m = [0.05; -0.1; 0.4];
x0 = nom.x(:, k);
x0(I.x.wd) = [0.02; -0.01; 0];
d0 = 1e-4*cos(1:I.ne).';
h = 0.01;
xa = x0;
xb = bnd_retract(x0, d0, I);
Phi = eye(I.ne);
for i = 1:50
    k1 = bnd_f(xa, u, m); k2 = bnd_f(xa + h/2*k1, u, m); k3 = bnd_f(xa + h/2*k2, u, m); k4 = bnd_f(xa + h*k3, u, m);
    xm = xa + h/2*k2;
    xm(I.x.q) = xm(I.x.q)/norm(xm(I.x.q));
    Phi = bnd_expm(bnd_lin(xm, u, m, {}, b.jac_eps)*h)*Phi;
    xa = xa + h/6*(k1 + 2*k2 + 2*k3 + k4);
    k1 = bnd_f(xb, u, m); k2 = bnd_f(xb + h/2*k1, u, m); k3 = bnd_f(xb + h/2*k2, u, m); k4 = bnd_f(xb + h*k3, u, m);
    xb = xb + h/6*(k1 + 2*k2 + 2*k3 + k4);
end
dq = quat_mult(xb(I.x.q)/norm(xb(I.x.q)), [xa(I.x.q(1)); -xa(I.x.q(2:4))]/norm(xa(I.x.q)));
d1 = zeros(I.ne, 1);
d1(I.e_noth) = xb(I.x_noq) - xa(I.x_noq);
d1(I.e.th) = 2*dq(2:4)*sign(dq(1));
d_lin = Phi*d0;
assert(norm(d1 - d_lin) < 1e-3*norm(d_lin));

%% Nominal: hover is feasible; the sweep turns at the commanded rate, about the thrust axis
assert(nom.feas.ok && nom.trim_res < 1e-10 && nom.feas.acc == 0);
assert(abs(nom.bank(end) - acos(nom.x(I.x.q(1), end)^2 - nom.x(I.x.q(2), end)^2 - nom.x(I.x.q(3), end)^2 ...
    + nom.x(I.x.q(4), end)^2)) < 1e-9);
sw = hov;
sw.traj = 'sweep';
sw.T_sweep = 6;
noms = bnd_nominal(p, bs, sw, m);
kk = find(noms.t > bs.t_loss + 1 & noms.t < bs.t_loss + 3);
assert(all(abs(sqrt(sum(noms.omega(:, kk).^2, 1)) - p.yaw.rate) < 0.02*p.yaw.rate));
Rk = quat2rot_hamilton(noms.x(I.x.q, kk(1)));
% the turn is about the thrust axis, up to the small change of the trim tilt with heading (CB drag x ~= y)
assert(abs(Rk(:, 3).'*(Rk*noms.omega(:, kk(1))))/norm(noms.omega(:, kk(1))) > 0.98);

%% Posterior CRB: P stays positive definite; GNSS fixes the position; added information never hurts
% (barometer, uplink, wind-rate prior add measurements; keeping wd or b_m at
% t_loss is a different model than the reset, not more information, so it is
% not tested here)
o = bnd_opt(bs);
r = bnd_pcrb(lin, nom, bs, o);
assert(all(r.P_diag(:) > 0));
assert(min(eig(r.P_loss)) > 0);
assert(sqrt(trace(r.P_ph(:, :, r.k_loss - 1))) < 0.9*sqrt(2)*bs.sig0.p);
assert(all(diff(squeeze(r.P_ph(1, 1, r.k_loss:end))) > 0));
s0 = bnd_summary(r, nom, bs);
for opt = {{'baro', true}, {'uplink', 0.2}, {'wd_prior', 0.005}}
    s1 = bnd_summary(bnd_pcrb(lin, nom, bs, bnd_opt(bs, opt{1}{:})), nom, bs);
    assert(s1.metric(1) <= s0.metric(1)*(1 + 1e-9) && s1.pos(1) <= s0.pos(1)*(1 + 1e-9));
end
o.closed_loop = true;
rc = bnd_pcrb(lin, nom, bs, o);
assert(norm(rc.P_diag - r.P_diag) < 1e-12*norm(r.P_diag));
assert(norm(rc.M(:, :, r.k_loss - 1)) == 0 && norm(rc.M(:, :, end)) > 0);
assert(abs(s0.drift(1) - 0.5*b.g*s0.metric(1)*bs.T_drift(1)^2) < 1e-12);

%% Gramian at hover: with the calibration known, the tilt hides behind a rotation about B and a ramp g*tilt
G = bnd_gramian(lin, nom, bs, bnd_opt(bs));
s = G.cal_known;
assert(s.n_tilt == 1);
assert(s.ang_B(1) < 1*pi/180);
v = s.tilt_dirs(:, 1);
it = [find(strcmp(G.names, 'tilt_N')), find(strcmp(G.names, 'tilt_E'))];
iw = [find(strcmp(G.names, 'wd_N')), find(strcmp(G.names, 'wd_E'))];
assert(abs(norm(v(iw))/norm(v(it)) - b.g) < 0.01*b.g);
assert(G.full.n_pos == 3 && G.full.n_off == 3 && G.full.n_yaw == 1);
assert(all(isinf(G.tilt_sig)) && isfinite(G.index) && G.index > 0);
Gb = bnd_gramian(lin, nom, bs, bnd_opt(bs, 'baro', true));
assert(Gb.full.n_pos == 2 && Gb.full.n_off == 2);

%% BND_EXPM matches a Taylor reference and keeps the velocity-wind offset exact over the window
A = lin.A(:, :, end);
M = A*0.1;
T = eye(I.ne);
term = eye(I.ne);
for n = 1:40
    term = term*M/n;
    T = T + term;
end
assert(norm(bnd_expm(M) - T) < 1e-13*norm(T));
off = zeros(I.ne, 1);
off(I.e.v(1)) = 1;
off(I.e.wm(1)) = 1;
y = off;
for n = 1:600
    y = bnd_expm(lin.A(:, :, end)*0.1)*y;
end
ex = off;
ex(I.e.p(1)) = 60;
assert(norm(y - ex) < 1e-9);
w = [0.3; -0.2; 0.5];
W = [0, -w(3), w(2); w(3), 0, -w(1); -w(2), w(1), 0];
a = norm(w);
assert(norm(bnd_expm(W) - (eye(3) + sin(a)/a*W + (1 - cos(a))/a^2*W*W)) < 1e-14);

%% Complex-step Jacobians agree with central differences and do not depend on the step
k = numel(nom.t);
u.T = nom.T(k);
u.omega_m = nom.omega(:, k) + [0.02; 0.01; -0.03];
xk = nom.x(:, k);
xk(I.x.wd) = [0.01; -0.02; 0.005];
sens = {'acc', 'mag', 'baro', 'gnss', 'uplink'};
[A1, H1] = bnd_lin(xk, u, m, sens, 1e-20);
[A2, H2] = bnd_lin(xk, u, m, sens, 1e-30);
assert(isreal(A1) && isreal(H1));
assert(norm(A1 - A2) < 1e-13*norm(A1) && norm(H1 - H2) < 1e-13*norm(H1));
Hf = zeros(size(H1));
for j = 1:I.ne
    d = zeros(I.ne, 1);
    d(j) = 1e-6;
    Hf(:, j) = (bnd_h(bnd_retract(xk, d, I), u, m, sens) - bnd_h(bnd_retract(xk, -d, I), u, m, sens))/2e-6;
end
assert(norm(H1 - Hf) < 1e-7*norm(H1));

%% Class: thresholds of the criterion and the feasibility rule
f.ok = true;
assert(strcmp(bnd_class(struct('metric', [2.9e-3; 1e-3]), f, b), 'STRONG'));
assert(strcmp(bnd_class(struct('metric', [9e-3; 5e-3]), f, b), 'USEFUL'));
assert(strcmp(bnd_class(struct('metric', [20e-3; 2e-3]), f, b), 'USEFUL'));
assert(strcmp(bnd_class(struct('metric', [20e-3; 4e-3]), f, b), 'WEAK'));
f.ok = false;
[cls, base] = bnd_class(struct('metric', [2e-3; 1e-3]), f, b);
assert(strcmp(cls, 'USEFUL') && strcmp(base, 'STRONG'));
