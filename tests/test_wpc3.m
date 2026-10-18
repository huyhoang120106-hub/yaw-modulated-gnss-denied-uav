% TEST_WPC3 Script-based matlab.unittest tests for WP-C3 (experiments/wpc3).
% Run: addpath('checks'); add_project_paths; runtests('tests/test_wpc3.m')
% (GNU Octave: run('tests/test_wpc3.m') after add_project_paths.)
% Each section is one test and uses only the variables defined above the first section.

root = add_project_paths();
addpath(fullfile(root, 'experiments', 'wpr'));
addpath(fullfile(root, 'experiments', 'wpc'));
addpath(fullfile(root, 'experiments', 'wpc2'));
addpath(fullfile(root, 'experiments', 'wpc3'));
p = params_default();
w = wpr_params(p);
c3 = wpc3_params(p, w);
tau = 0:120;
kreq = 1 + 0.5*exp(-((tau - 80)/15).^2) + 0.2*(tau > 100);

%% Settings cite a source; fresh seeds are disjoint from every earlier seed set
[untagged, n_values] = param_source_tags(fullfile(root, 'experiments', 'wpc3', 'wpc3_params.m'));
assert(isempty(untagged), strjoin(untagged, '; '));
assert(n_values >= 10);
report = p.proto2d.mc.seed0 + (0:p.proto2d.mc.runs - 1);
assert(numel(c3.fresh_seeds) == 200 && isempty(intersect(c3.fresh_seeds, [w.seeds, c3.c2.fresh_seeds, report])));
assert(isequal(c3.knots, [0 30 60 90 120]) && isequal(c3.widths, [5 15 30 50]));

%% The knot solution covers kreq and no random feasible knot set has a smaller sum
[k, info] = wpc3_knots(tau, kreq, c3.knots, c3.k_step, c3.k_min);
assert(info.slack >= 0 && all(k >= 1));
rs = rand_stream(3);
U = stream_rand(rs, 5, 5000);
for i = 1:size(U, 2)
    kk = 1 + U(:, i).';
    if all(interp1(c3.knots, kk, tau) >= kreq)
        assert(sum(kk) >= info.sum - 5*c3.k_step);
    end
end

%% With kreq = 1 everywhere the knots stay at 1
[k1, i1] = wpc3_knots(tau, ones(size(tau)), c3.knots, c3.k_step, c3.k_min);
assert(all(abs(k1 - 1) <= c3.k_step + 1e-12) && i1.slack >= 0);

%% Coverage by construction: the inflated ellipse covers at least 95% at every point
rs = rand_stream(5);
d2 = -2*log(stream_rand(rs, 50, numel(tau))).*(1 + tau/60);   % chi^2_2 scaled up over time
q = sort(d2, 1);
kr = max(1, sqrt(q(48, :)/c3.c2.chi2_2_95));
[kd, idd] = wpc3_knots(tau, kr, c3.knots, c3.k_step, c3.k_min);
kt = idd.kfun(tau);
assert(all(mean(d2./kt.^2 <= c3.c2.chi2_2_95, 1) >= 0.95));
