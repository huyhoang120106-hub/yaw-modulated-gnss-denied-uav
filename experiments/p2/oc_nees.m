function q = oc_nees(e2, j, tau0, taus, win)
%OC_NEES Stage OC (analysis/staged/env/OC_criteria.md): position NEES of one flyer on the final pass.
%   q = OC_NEES(e2, j, tau0, taus): e2 the final-pass env log (t [s after the first loss], ev error vectors, Pp
%   position covariances [P_NN; P_NE; P_EE], 1 Hz; truth for the log only); j the flyer's bank index (rows
%   2j+(1:2) of ev, 3j+(1:3) of Pp); tau0 the final entry time after the first loss [s]; taus [s] times after the
%   entry. Per tau, the sample nearest tau0 + tau within 0.5 s (NaN if none, or its values are missing):
%     q.nees  e' P^-1 e;   q.e  |e| [m];   q.s  sqrt(trace P) [m].
%   win (optional) [s], e.g. [-60 -1]: q.ng, the NEES of every sample at win(1) <= t - tau0 <= win(2) (the GNSS
%   phase before the entry; OC_criteria.md, revised after the pilot).
n = numel(taus);
q = struct('nees', NaN(1, n), 'e', NaN(1, n), 's', NaN(1, n), 'ng', zeros(1, 0));
if isempty(e2.t)
    return;
end
if nargin >= 5 && ~isempty(win)
    for k = find(e2.t - tau0 >= win(1) - 1e-9 & e2.t - tau0 <= win(2) + 1e-9)
        q.ng(end + 1) = nees1(e2, j, k);
    end
    q.ng = q.ng(~isnan(q.ng));
end
for i = 1:n
    [dmin, k] = min(abs(e2.t - (tau0 + taus(i))));
    if dmin > 0.5
        continue;
    end
    [q.nees(i), q.e(i), q.s(i)] = nees1(e2, j, k);
end
end

function [v, en, s] = nees1(e2, j, k)
e = e2.ev(2*j + (1:2), k);
pl = e2.Pp(3*j + (1:3), k);
v = NaN;
en = NaN;
s = NaN;
if any(isnan(e)) || any(isnan(pl))
    return;
end
P = [pl(1) pl(2); pl(2) pl(3)];
v = e.'*(P\e);
en = norm(e);
s = sqrt(pl(1) + pl(3));
end
