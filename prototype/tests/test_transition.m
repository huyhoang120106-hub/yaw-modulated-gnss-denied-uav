function test_transition()
%TEST_TRANSITION The error-state transition matrix matches the nominal
%   propagation: prop(x [+] dx) [-] prop(x) ~ F*dx.
rng(3);
ix = eskf_index();
P = default_params();
dt = 1e-3;
P.sim.dt = dt;
X0.p = [1; 2; 3];
X0.v = [2; -1; 0.5];
X0.R = euler_to_rot(0.2, -0.1, 1.0);
est = eskf_init(P, X0);
est.x.bg = [0.01; -0.02; 0.005];
est.x.ba = [0.1; -0.2; 0.05];
est.x.w = [3; -2];
omega_m = [0.3; -0.5; 0.8];
acc_m = [1.2; -0.7; 9.5];
F = eskf_transition(est.x, omega_m, acc_m, dt);

e1 = eskf_propagate(est, omega_m, acc_m, dt);
for j = 1:ix.n
    dx = zeros(ix.n, 1);
    dx(j) = 1e-5;
    pert = est;
    pert.x = eskf_inject(est.x, dx, ix);
    e2 = eskf_propagate(pert, omega_m, acc_m, dt);
    d = state_diff(e2.x, e1.x, ix);
    err = norm(d - F*dx)/1e-5;
    % F is first order in dt; allow O(dt^2) relative error.
    assert(err < 5e-3, sprintf('transition column %d mismatch %.2e', j, err));
end
end

function d = state_diff(a, b, ix)
d = zeros(ix.n, 1);
d(ix.p) = a.p - b.p;
d(ix.v) = a.v - b.v;
d(ix.th) = logm_so3(b.R'*a.R);
d(ix.bg) = a.bg - b.bg;
d(ix.ba) = a.ba - b.ba;
d(ix.w) = a.w - b.w;
end
