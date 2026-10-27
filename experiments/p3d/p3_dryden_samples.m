function y = p3_dryden_samples(wd, V, axis, dt, n, runs, seed)
%P3_DRYDEN_SAMPLES Samples of one Dryden gust axis for the Step 1 PSD check.
%   y = P3_DRYDEN_SAMPLES(wd, V, axis, dt, n, runs, seed), wd = P3_PARAMS(p).wind,
%   axis 1 (u), 2 (v) or 3 (w): n samples at dt of runs independent runs (n x runs),
%   each started from the stationary distribution, noise from RAND_STREAM(seed).
D = dryden3_disc(V, dt, wd);
rs = rand_stream(seed);
% stationary start: iterate the covariance recursion to convergence
P = zeros(5);
for k = 1:200000
    Pn = D.Phi*P*D.Phi.' + D.L*D.L.';
    if max(abs(Pn(:) - P(:))) < 1e-14*max(abs(Pn(:)))
        break;
    end
    P = Pn;
end
Lp = chol(Pn + 1e-15*eye(5), 'lower');
x = Lp*stream_randn(rs, 5, runs);
c = D.C(axis, :);
y = zeros(n, runs);
for k = 1:n
    x = D.Phi*x + D.L*stream_randn(rs, 5, runs);
    y(k, :) = c*x;
end
end
