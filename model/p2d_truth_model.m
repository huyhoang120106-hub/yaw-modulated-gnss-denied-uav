function tm = p2d_truth_model(p)
%P2D_TRUTH_MODEL Truth model of the 2D prototype from the parameters.
%   tm = P2D_TRUTH_MODEL(p): g, m, horizontal drag tm.drag (d0, D1, D2: rows and
%   columns x, y of p.drag, CB quadratic fit), sub-step h = p.sim.dt_truth,
%   n_sub sub-steps per filter step, gust coefficients of the OU process
%   (GAUSS_MARKOV_COEFFS over one sub-step).
q = p.proto2d;
tm.g = p.g;
tm.m = p.uav.m;
tm.drag.d0 = p.drag.d0(1:2);
tm.drag.D1 = p.drag.D1(1:2, 1:2);
tm.drag.D2 = p.drag.D2(1:2, 1:2);
tm.n_sub = q.n_sub;
tm.h = p.sim.dt_filter/q.n_sub;
[tm.gust_a, tm.gust_s] = gauss_markov_coeffs(tm.h, q.gust.tau, q.gust.sigma);
tm.wbar = p.wind.mean_speed*[cos(p.wind.mean_dir); sin(p.wind.mean_dir)];
end
