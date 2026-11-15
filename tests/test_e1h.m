% TEST_E1H Script-based tests for E1H_WIND (stage O2, estimator E1h): the structure-function fit recovers
% the intensity and time constant of a Gauss-Markov wind from the GNSS-velocity / air-velocity series,
% also under white measurement noise larger than the wind, and abstains as E1G_GUST.
% Run: addpath('checks'); add_project_paths; runtests('tests/test_e1h.m')
root = add_project_paths();
addpath(fullfile(root, 'experiments', 'p2'));
rs = rand_stream(92105);
h = 0.2;                            % fix interval (5 Hz)
n = 15000;                          % 3000 s
tj = (0:n - 1)*h;
sw = 0.8;
Tw = 7;
a = exp(-h/Tw);
z = stream_randn(rs, 2, n);
w = zeros(2, n);
w(:, 1) = sw*z(:, 1);
for k = 2:n
    w(:, k) = a*w(:, k - 1) + sqrt(1 - a^2)*sw*z(:, k);
end
V = [5; 0.5];
F = repmat(-0.3*V, 1, n);           % constant drag force: the air velocity does not fluctuate
g = struct('an', 0.78, 'V_min', 2, 'n_min', 50, 'sf_lag_s', [0.2 0.4 1 2 5 10 20 40], 'sf_nwin', 5, ...
    'sf_T', logspace(log10(0.5), log10(300), 200));
[s0, T0, info0] = e1h_wind(tj, w + [3; -1], F, V, g);   % shared by the sections (MATLAB: each section sees
                                    % only the code before the first section)

%% Noise-free: sigma and tau recovered
info = info0;
assert(~info.ab && abs(s0/sw - 1) < 0.15 && abs(T0/Tw - 1) < 0.3, sprintf('sigma %.3f tau %.2f', s0, T0));

%% White measurement noise 1.2 m/s (above the wind): still recovered, noise found
zn = stream_randn(rs, 2, n);
[s, T, info] = e1h_wind(tj, w + 1.2*zn, F, V, g);
assert(abs(s/sw - 1) < 0.2 && abs(T/Tw - 1) < 0.4 && abs(info.sn/1.2 - 1) < 0.1, ...
    sprintf('noisy: sigma %.3f tau %.2f sn %.3f', s, T, info.sn));

%% A trend is not removed: a slow drift raises the long-lag structure (larger tau or sigma)
[s2, T2] = e1h_wind(tj, w + [0.02; 0]*tj, F, V, g);
assert(s2^2*(1 - exp(-40/T2)) > 1.1*s0^2*(1 - exp(-40/T0)), 'drift kept');

%% Abstains at low air speed as E1G_GUST; NaN with too few fixes
[s, ~, info] = e1h_wind(tj, w, F, [1; 0], g);
assert(isnan(s) && info.ab);
[s, ~, info] = e1h_wind(tj(1:20), w(:, 1:20), F(:, 1:20), V, g);
assert(isnan(s) && ~info.ab);
disp('test_e1h PASS');
