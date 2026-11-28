% TEST_E2_WIND_LAW Estimator E2: the wind law from a synthetic wind estimate of known gust, random walk and scatter.
root = add_project_paths();
rs = rand_stream(5);
n = 900;                                   % 15 min at 1 Hz
T = 20; sig = 1.0; q = 0.05; sn = 0.3;
a = exp(-1/T);
g1 = zeros(2, n); rw = zeros(2, n);
z = stream_randn(rs, 2, n);
zr = stream_randn(rs, 2, n);
g1(:, 1) = sig*z(:, 1);
for k = 2:n
    g1(:, k) = a*g1(:, k - 1) + sig*sqrt(1 - a^2)*z(:, k);
    rw(:, k) = rw(:, k - 1) + q*zr(:, k);
end
W = [6; 2] + g1 + rw + sn*stream_randn(rs, 2, n);
t = 0:n - 1;
keep = true(1, n); keep(301:400) = false;  % an outage: no samples
g.e2_lags = [1 2 3 5 7 10 15 20 30 45 60 90 120 180 240 300];
g.e2_npair = 30;
g.sf_T = logspace(log10(0.5), log10(300), 120);
[law, info] = e2_wind_law(t(keep), W(:, keep), g);
assert(info.ok, 'fitted');
assert(abs(law.T/T - 1) < 0.6 && abs(law.sig/sig - 1) < 0.4, sprintf('gust law T %.1f sig %.2f', law.T, law.sig));
assert(law.q > 0.02 && law.q < 0.12, sprintf('random walk q %.3f', law.q));
assert(abs(law.sn/sn - 1) < 0.5, sprintf('scatter %.2f', law.sn));
[law0, i0] = e2_wind_law(t(1:2), W(:, 1:2), g);
assert(isempty(law0) && ~i0.ok, 'too few samples: no law');
disp('test_e2_wind_law PASS');
