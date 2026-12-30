% TEST_E1G Script-based matlab.unittest tests for estimator E1g (stage E1a): E1G_GUST, E1G_PRE, E1G_POST.
% Run: addpath('checks'); add_project_paths; runtests('tests/test_e1g.m')
% (GNU Octave: run('tests/test_e1g.m') after add_project_paths.)

root = add_project_paths();
addpath(fullfile(root, 'experiments', 'p2'));
rs = rand_stream(92102);
dt = 0.02;
nt = 20000;
t = (0:nt - 1)*dt;
ar = @(z, tau, sd) filter(sqrt(1 - exp(-2*dt/tau))*sd, [1, -exp(-dt/tau)], z, sd*z(:, 1), 2);
wg = [ar(stream_randn(rs, 1, nt), 8, 0.5); ar(stream_randn(rs, 1, nt), 8, 0.5)];
uo = [ar(stream_randn(rs, 1, nt), 5, 0.3); ar(stream_randn(rs, 1, nt), 5, 0.3)];
na = stream_randn(rs, 2, nt);
nv = stream_randn(rs, 2, nt);
V = [5; 1];
an = 0.28/0.36;
M = diag([0.3, 0.3*an]);
v = V + uo;
f = zeros(2, nt);
for i = 1:nt
    f(:, i) = -M*(norm(v(:, i))*v(:, i));
end
psi = 0.3;
ug = rot2d(psi)*(v + wg) + 0.07*nv;
ba = [0.05; -0.03];
g = struct('an', an, 'V_min', 2, 'h', 0.1, 'n_min', 50);
L = [t; repmat(V, 1, nt); zeros(10, nt); f + ba + 0.85*na; repmat(ba, 1, nt); zeros(2, nt); ug; ...
    repmat(psi, 1, nt)];
L(20:21, mod(0:nt - 1, 10) ~= 0) = NaN;
k = true(1, nt);

%% E1G_GUST equals G1_STAT on the same blocks
s1 = g1_stat(L, k, g);
kf = find(isfinite(L(20, :)));
kf = kf(t(kf) - g.h >= t(1) & t(kf) + g.h <= t(end));
F = zeros(2, numel(kf));
U = zeros(2, numel(kf));
for j = 1:numel(kf)
    b = t >= t(kf(j)) - g.h & t < t(kf(j)) + g.h;
    F(:, j) = mean(L(14:15, b) - L(16:17, b), 2);
    U(:, j) = rot2d(psi).'*L(20:21, kf(j));
end
[s2, ab2] = e1g_gust(t(kf), U, F, V, g);
assert(~ab2 && abs(s2 - s1) < 1e-12*s1, sprintf('%.15g %.15g', s1, s2));
[s3, ab3] = e1g_gust(t(kf), U, F, [1; 3], g);
assert(ab3 && isnan(s3));
gl = g;
gl.est = 'lag1';
s4 = e1g_gust(t(kf), U, F, V, gl);
s_true = sqrt((var(wg(1, :) - mean(wg(1, :))) + var(wg(2, :) - mean(wg(2, :))))/2);
assert(abs(s4/s_true - 1) < 0.1 && abs(s4/s2 - 1) < 0.1, sprintf('lag1 %.3f lag12 %.3f true %.3f', s4, s2, s_true));

%% E1G_PRE: the white-noise estimate converges to the accelerometer's per-sample variance
E = struct('g', struct('a_n', exp(-0.005/5), 's_nom2', 0.01^2), 'oc', struct('Ram', diag([0.02 0.02 0.01])), ...
    'dn', [0; 0], 'ap', [NaN; NaN]);
z = stream_randn(rs, 2, 20000);
for i = 1:20000
    [E, ob] = e1g_pre(E, [3; -1] + [0.85; 0.15].*z(:, i));
end
assert(all(abs(E.dn./[0.85; 0.15].^2 - 1) < 0.15));
assert(norm(diag(ob.Ram(1:2, 1:2)) - (0.02 + E.dn - 0.01^2)) < 1e-12 && ob.Ram(3, 3) == 0.01);

%% E1G_POST: blocks around each fix (filter rate), no accumulation before t0 or from k_loss on, gust update
ge = 40;
dtf = 0.005;
gg = struct('t0', 1, 'T_min', 2, 'T_upd', 1, 'an', an, 'V_min', 2, 'n_min', 5, 'sig_floor', 0.05);
E = struct('g', gg, 'oc', struct('Qd', zeros(23)), 'sv', [0; 0], 'sb', [0; 0], 'ns', 0, 'as', [0; 0], 'nb', 0, ...
    'kf', NaN, 'uf', [NaN; NaN], 'T', zeros(1, 0), 'U', zeros(2, 0), 'A', zeros(2, 0), 's', NaN, 'abst', false, ...
    'tu', -Inf);
xs = zeros(23, 1);
xs(3:4) = [6; 0.5];
k_loss = 2000;
for kk = 1:2400
    zv = [NaN; NaN];
    if mod(kk, ge) == 0
        zv = [6; 0.5] + 0.3*[sin(0.7*kk*dtf); cos(0.3*kk*dtf)];
    end
    E = e1g_post(E, xs, [kk; -0.05*36 + 0.01*sin(kk)], zv, kk, k_loss, ge, dtf, 10);
end
assert(abs(E.T(1) - 240*dtf) < 1e-12 && E.T(end) <= (k_loss - 1)*dtf && all(abs(diff(E.T) - ge*dtf) < 1e-12));
assert(all(abs(E.A(1, :) - (E.T/dtf - 0.5)) < 1e-9));
assert(E.ns == k_loss - 1 - 200 + 1);
assert(isfinite(E.s) && ~E.abst);
[~, s_g] = gauss_markov_coeffs(dtf, 10, max(E.s, gg.sig_floor));
assert(norm(E.oc.Qd(15:16, 15:16) - s_g^2*eye(2)) < 1e-15);
