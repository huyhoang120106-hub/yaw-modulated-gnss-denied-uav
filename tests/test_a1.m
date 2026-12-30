% Script-based tests of the stage A1 floors (analysis/staged/A1_criteria.md, T1 and T2).
root = fileparts(fileparts(mfilename('fullpath')));
addpath(fullfile(root, 'bound'));
addpath(fullfile(root, 'wind'));
addpath(fullfile(root, 'experiments'));
% shared by the sections (matlab.unittest runs each section with this preamble only)
sigma = 0.8;
t = [0.5 2 10 40 150];
L = 116;
V = 6;
%% T1: OU closed form = augmented Lyapunov; asymptotes
tau = 20;
A = [-1/tau 0; 1 0];
Q = [2*sigma^2/tau 0; 0 0];
for i = 1:numel(t)
    M = expm([-A, Q; zeros(2), A.']*t(i));
    P = M(3:4, 3:4).'*M(1:2, 3:4);
    assert(abs(a1_floor_ou(sigma, tau, t(i))/P(2, 2) - 1) < 1e-6);
end
ts = 1e-3*tau;
assert(abs(a1_floor_ou(sigma, tau, ts)/(2*sigma^2/(3*tau)*ts^3) - 1) < 0.01);
tl = 1e3*tau;
assert(abs(a1_floor_ou(sigma, tau, tl)/(2*sigma^2*tau*tl) - 1) < 0.01);
%% T1b: the Dryden along-wind floor equals the OU floor with tau = L/V
F = a1_floor_dryden(sigma, L, V, t);
for i = 1:numel(t)
    assert(abs(F(1, 1, i)/a1_floor_ou(sigma, L/V, t(i)) - 1) < 1e-6);
end
%% T2: Dryden floor vs Monte Carlo of WPN_DRYDEN2 from a zero state (2000 paths)
h = 0.05;
D = wpn_dryden2(V, h, sigma, L);
N = 2000;
tt = [10 30 60];
kk = round(tt/h);
rs = rand_stream(1);
x = zeros(3, N);
y = zeros(2, N);
Y = zeros(2, N, numel(tt));
j = 1;
for k = 1:kk(end)
    w0 = D.C*x;
    x = D.Phi*x + D.L*stream_randn(rs, 3, N);
    y = y + (w0 + D.C*x)/2*h;       % trapezoidal integral of the gust
    if k == kk(j)
        Y(:, :, j) = y;
        j = j + 1;
    end
end
Ft = a1_floor_dryden(sigma, L, V, tt);
z = 2.5758;                         % 99 % chi-square interval (Wilson-Hilferty)
lo = (1 - 2/(9*N) - z*sqrt(2/(9*N)))^3;
hi = (1 - 2/(9*N) + z*sqrt(2/(9*N)))^3;
for j = 1:numel(tt)
    for a = 1:2
        r = mean(Y(a, :, j).^2)/Ft(a, a, j);   % mean known zero
        assert(r >= lo && r <= hi, sprintf('T2 t = %g axis %d: ratio %.3f outside [%.3f, %.3f]', tt(j), a, r, lo, hi));
    end
end
disp('test_a1: pass');
