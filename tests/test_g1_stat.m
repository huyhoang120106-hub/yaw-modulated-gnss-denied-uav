% TEST_G1_STAT Script-based matlab.unittest tests for stage G1 (G1_STAT).
% Run: addpath('checks'); add_project_paths; runtests('tests/test_g1_stat.m')
% (GNU Octave: run('tests/test_g1_stat.m') after add_project_paths.)
% Synthetic log: known gust and own-motion series, quadratic drag, white accelerometer noise (motor
% vibration level) and white GNSS velocity noise; the statistic must recover the gust intensity
% without being told either noise level.

root = add_project_paths();
addpath(fullfile(root, 'experiments', 'p2'));
rs = rand_stream(92101);
dt = 0.02;
nt = 30000;
t = (0:nt - 1)*dt;
ar = @(z, tau, sd) filter(sqrt(1 - exp(-2*dt/tau))*sd, [1, -exp(-dt/tau)], z, z(:, 1)*0 + sd*z(:, 1), 2);
wg = [ar(stream_randn(rs, 1, nt), 8, 0.5); ar(stream_randn(rs, 1, nt), 8, 0.5)];
uo = [ar(stream_randn(rs, 1, nt), 5, 0.3); ar(stream_randn(rs, 1, nt), 5, 0.3)];
na = stream_randn(rs, 2, nt);
nv = stream_randn(rs, 2, nt);
V = [5; 1];
mx = 0.3;
an = 0.28/0.36;
M = diag([mx, mx*an]);
v = V + uo;
f = zeros(2, nt);
for i = 1:nt
    f(:, i) = -M*(norm(v(:, i))*v(:, i));
end
psi = 0.3;
ug = rot2d(psi)*(v + wg);
fix = mod(0:nt - 1, 10) == 0;
ba = [0.05; -0.03];
g = struct('an', an, 'V_min', 2, 'h', 0.1, 'n_min', 50);
k = true(1, nt);
dtr = @(x) x - polyval(polyfit(t, x, 1), t);
s_true = sqrt((var(dtr(wg(1, :))) + var(dtr(wg(2, :))))/2);
mk = @(sa, sv) [t; repmat(V, 1, nt); zeros(10, nt); f + ba + sa*na; repmat(ba, 1, nt); zeros(2, nt); ...
    ug + sv*nv; repmat(psi, 1, nt)];
L0 = mk(0, 0);
L0(20:21, ~fix) = NaN;
L1 = mk(0.85, 0.074);
L1(20:21, ~fix) = NaN;

%% Gust intensity recovered without noise (linearisation error only)
s0 = g1_stat(L0, k, g);
assert(abs(s0/s_true - 1) < 0.05, sprintf('s0 %.3f s_true %.3f', s0, s_true));

%% Motor vibration 0.85 m/s^2 and GNSS velocity noise: removed without being told the levels
[s1, ab1, I1] = g1_stat(L1, k, g);
assert(~ab1 && I1.n > 2900);
assert(abs(s1/s_true - 1) < 0.1, sprintf('s1 %.3f s_true %.3f', s1, s_true));
assert(abs(I1.mx/mx - 1) < 0.05);

%% Abstains when the mean air flow along body x is below V_min
L2 = L1;
L2(2, :) = 1;
[s2, ab2] = g1_stat(L2, k, g);
assert(ab2 && isnan(s2));

%% Too few fixes in the window: no reading, not an abstention
k3 = t < 5;
[s3, ab3] = g1_stat(L1, k3, g);
assert(~ab3 && isnan(s3));
