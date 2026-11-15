function [E, ob] = e1g_pre(E, acc)
%E1G_PRE Estimator E1g, requirement 5 (E1_gates.md): the filter estimates its own accelerometer white
%   noise and uses it. E.dn = exponential average (time constant E.g.tau_n) of the per-sample white
%   variance (acc_k - acc_k-1)^2 / 2 per horizontal axis (sensor data only; the drag force changes
%   negligibly over one filter step). ob = the current constants E.oc with the excess over the nominal
%   white variance E.g.s_nom2 added to the accelerometer measurement noise.
%   Stage V2 (E.g.noise_est = 'blk2', estimator E1j; analysis/staged/env/V12_criteria.md): real vibration
%   is coloured (RV2), so (acc_k - acc_k-1)^2 / 2 misses the noise a filter fusing every sample faces (by
%   0.4-78x on the RV2 vehicles). Instead E.dn is the exponential average (same time constant) of the
%   long-run variance at the block scale: per block of E.g.n_blk samples, with block means m_j,
%   n_blk (m_j - 2 m_j-1 + m_j-2)^2 / 6 (the second difference removes the slow drag signal; it equals the
%   per-sample variance for white noise), updated at each block end.
blk = isfield(E.g, 'noise_est') && strcmp(E.g.noise_est, 'blk2');
if blk
    E.bs = E.bs + acc;
    E.bn = E.bn + 1;
    if E.bn == E.g.n_blk
        m = E.bs/E.bn;
        if all(isfinite(E.bm(:)))
            s2 = E.g.n_blk*(m - 2*E.bm(:, 1) + E.bm(:, 2)).^2/6;
            E.dn = E.g.a_blk*E.dn + (1 - E.g.a_blk)*s2;
        end
        E.bm = [m, E.bm(:, 1)];
        E.bs = [0; 0];
        E.bn = 0;
    end
elseif all(isfinite(E.ap))
    E.dn = E.g.a_n*E.dn + (1 - E.g.a_n)*(acc - E.ap).^2/2;
end
E.ap = acc;
ob = E.oc;
if ~isfield(E.g, 'noise_adapt') || E.g.noise_adapt   % stage G3c: false = fixed (default) noise tuning
    ob.Ram(1:2, 1:2) = E.oc.Ram(1:2, 1:2) + diag(max(E.dn - E.g.s_nom2, 0));
end
end
