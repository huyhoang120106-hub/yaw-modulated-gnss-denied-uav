function test_meas_jacobians()
%TEST_MEAS_JACOBIANS Analytic measurement Jacobians match finite differences
%   taken through the ESKF injection x [+] dx.
rng(2);
ix = eskf_index();
P = default_params();
for trial = 1:5
    x = random_state();
    models = {@(s) meas_flow(s), @(s) meas_drag(s, P.est.drag), @(s) meas_alt(s), @(s) meas_heading(s)};
    names = {'flow', 'drag', 'alt', 'heading'};
    for m = 1:numel(models)
        [h0, H] = models{m}(x);
        Hn = zeros(size(H));
        eps_ = 1e-6;
        for j = 1:ix.n
            dx = zeros(ix.n, 1);
            dx(j) = eps_;
            hp = models{m}(eskf_inject(x, dx, ix));
            hm = models{m}(eskf_inject(x, -dx, ix));
            Hn(:, j) = (hp - hm)/(2*eps_);
        end
        err = max(abs(H(:) - Hn(:)));
        assert(err < 1e-6, sprintf('%s Jacobian mismatch %.2e', names{m}, err));
        assert(all(isfinite(h0)), sprintf('%s output not finite', names{m}));
    end
end
end

function x = random_state()
x.p = randn(3, 1);
x.v = 3*randn(3, 1);
x.R = euler_to_rot(0.3*randn, 0.3*randn, pi*(2*rand - 1));
x.bg = 0.01*randn(3, 1);
x.ba = 0.2*randn(3, 1);
x.w = 4*randn(2, 1);
end
