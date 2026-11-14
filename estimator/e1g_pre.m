function [E, ob] = e1g_pre(E, acc)
%E1G_PRE Estimator E1g, requirement 5 (E1_gates.md): the filter estimates its own accelerometer white
%   noise and uses it. E.dn = exponential average (time constant E.g.tau_n) of the per-sample white
%   variance (acc_k - acc_k-1)^2 / 2 per horizontal axis (sensor data only; the drag force changes
%   negligibly over one filter step). ob = the current constants E.oc with the excess over the nominal
%   white variance E.g.s_nom2 added to the accelerometer measurement noise.
if all(isfinite(E.ap))
    E.dn = E.g.a_n*E.dn + (1 - E.g.a_n)*(acc - E.ap).^2/2;
end
E.ap = acc;
ob = E.oc;
if ~isfield(E.g, 'noise_adapt') || E.g.noise_adapt   % stage G3c: false = fixed (default) noise tuning
    ob.Ram(1:2, 1:2) = E.oc.Ram(1:2, 1:2) + diag(max(E.dn - E.g.s_nom2, 0));
end
end
