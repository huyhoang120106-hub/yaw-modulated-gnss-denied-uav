function test_dryden()
%TEST_DRYDEN Gust statistics match the MIL-F-8785C intensities and the mean wind.
rng(4);
P = default_params();
dt = 0.2;
W = dryden_init(P.wind, dt);
N = 100000;               % 20000 s, ~700 longitudinal correlation times
g = zeros(3, N);
for k = 1:N
    [W, w] = dryden_step(W);
    g(:, k) = w;
end
mean_err = norm(mean(g, 2) - W.mean);
assert(mean_err < 0.1, sprintf('mean wind error %.3f m/s', mean_err));
gw = W.R_wind'*(g - W.mean);       % gusts in wind axes
s = std(gw, 0, 2);
rel = abs(s./W.sigma - 1);
assert(all(rel < 0.1), sprintf('gust std off by %s', mat2str(rel', 3)));

P.wind.turbulence = false;
W = dryden_init(P.wind, dt);
[~, w] = dryden_step(W);
assert(norm(w - W.mean) == 0, 'turbulence off must give the mean wind');
end
