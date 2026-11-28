function q = oc_nees(e2, j, tau0, taus)
%OC_NEES Stage OC (analysis/staged/env/OC_criteria.md): position NEES of one flyer on the final pass.
%   q = OC_NEES(e2, j, tau0, taus): e2 the final-pass env log (t [s after the first loss], ev error vectors, Pp
%   position covariances [P_NN; P_NE; P_EE], 1 Hz; truth for the log only); j the flyer's bank index (rows
%   2j+(1:2) of ev, 3j+(1:3) of Pp); tau0 the final entry time after the first loss [s]; taus [s] times after the
%   entry. Per tau, the sample nearest tau0 + tau within 0.5 s (NaN if none, or its values are missing):
%     q.nees  e' P^-1 e;   q.e  |e| [m];   q.s  sqrt(trace P) [m].
n = numel(taus);
q = struct('nees', NaN(1, n), 'e', NaN(1, n), 's', NaN(1, n));
if isempty(e2.t)
    return;
end
for i = 1:n
    [dmin, k] = min(abs(e2.t - (tau0 + taus(i))));
    if dmin > 0.5
        continue;
    end
    e = e2.ev(2*j + (1:2), k);
    pl = e2.Pp(3*j + (1:3), k);
    if any(isnan(e)) || any(isnan(pl))
        continue;
    end
    P = [pl(1) pl(2); pl(2) pl(3)];
    q.nees(i) = e.'*(P\e);
    q.e(i) = norm(e);
    q.s(i) = sqrt(pl(1) + pl(3));
end
end
