function mc = monte_carlo(P, S, runs)
%MONTE_CARLO Repeat every scenario over random seeds and IMU biases.
%   mc = MONTE_CARLO(P, S, runs) flies each scenario in S runs times. Run r
%   uses the same seed (turbulence, sensor noise) and the same randomly drawn
%   truth IMU biases for every scenario (common random numbers), so the
%   policies are compared on identical conditions.
%   mc.names{i}, mc.metrics{i} is a struct array of COMPUTE_METRICS results.

ns = numel(S);
mc.names = cell(1, ns);
mc.metrics = cell(1, ns);
for i = 1:ns
    mc.names{i} = S{i}.name;
end
for r = 1:runs
    Pr = P;
    Pr.sim.seed = 1000 + r;
    rng(Pr.sim.seed + 500000);
    Pr.imu.acc_bias = P.est.sig0.ba*randn(3, 1);
    Pr.imu.gyro_bias = P.est.sig0.bg*randn(3, 1);
    for i = 1:ns
        out = run_scenario(Pr, S{i});
        if r == 1
            mc.metrics{i} = out.metrics;
        else
            mc.metrics{i}(r) = out.metrics;
        end
        fprintf('  MC run %d/%d  %-32s drift %.2f m  ba err %.3f m/s^2\n', ...
            r, runs, S{i}.name, out.metrics.outage_drift, out.metrics.ba_err);
    end
end
end
