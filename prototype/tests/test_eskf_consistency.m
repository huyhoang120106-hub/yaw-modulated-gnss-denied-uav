function test_eskf_consistency()
%TEST_ESKF_CONSISTENCY Short closed-loop flight: the filter stays consistent
%   (flow NIS near its 2 degrees of freedom) and the flight stays on track.
P = default_params();
P.sim.T = 20;
P.flow.outage = [];
scen = struct('name', 'test', 'yaw', struct('type', 'sinusoid', 'psi0', 0, ...
    'amp', 45*pi/180, 'period', 12));
out = run_scenario(P, scen);
nis = out.nis_flow(~isnan(out.nis_flow));
nis = nis(round(end/4):end);
assert(mean(nis) > 1.2 && mean(nis) < 3.0, sprintf('mean flow NIS %.2f', mean(nis)));
assert(all(isfinite(out.p_hat(:))), 'estimate diverged');
assert(out.metrics.track_rmse_xy < 0.5, sprintf('tracking RMSE %.2f m', out.metrics.track_rmse_xy));
ev = out.v_hat - out.v;
assert(sqrt(mean(sum(ev(:, round(end/2):end).^2, 1))) < 0.1, 'velocity estimate error too large');
end
