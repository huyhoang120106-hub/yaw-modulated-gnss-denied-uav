function veh = rf_vehicle(o, d, b, cut)
%RF_VEHICLE Vehicle layer (RF_criteria.md Section 4): the drag of an unknown quadrotor and its constant body x, y offset, from the log before CUT only; one function, the same result for every filter.
%   veh = RF_VEHICLE(o, d, b, cut): o = the epochs of the alignment pass (RF_FLY with keep, a strapdown filter with GNSS whose drag measurement has no weight): attitude and accelerometer bias.
%   The fit is the one of E2 at S8 (E3_DRAGFIT_SM: linear, quadratic or mixed drag, wind a slowly varying unknown held by the constant law of S7) on the accelerometer means over each GNSS interval.
%   veh: cal (E3G_CAL_APPLY's input), off (2 x 1, m/s^2).
dt = d.dt;
n = numel(o.k);
A = squeeze(mean(reshape(d.acc(1:2, 21:20 + 40*(n - 1)), 2, 40, n - 1), 2));        % mean over the 40 steps centred on epoch j (step 40 j)
j = 1:n - 1;
[~, i] = ismember(o.k(j), d.kg);
U = d.zv(:, i);
t = o.k(j)*dt;
ok = d.t_last(i) + 0.1 <= cut & all(isfinite(U), 1) & all(isfinite(o.R(:, j)), 1) & t >= max(b.r.t_settle, cut - b.r.T_fit);     % 0.1 s: the half interval after the epoch
ba = o.ba(:, find(ok, 1, 'last'));
w = wpr_params(b.p);
g = e1g_params(b.p, w);
sa = sqrt(max(o.dn(:, find(ok, 1, 'last')), b.r.acc_nd^2/dt)/40);
v = U(:, ok);
veh.cal = e3_dragfit_sm(v, reshape(o.R(:, ok), 3, 3, []), A(:, ok) - ba*ones(1, sum(ok)), g, b.r.law, t(ok), [0; 0], sa);
veh.off = veh.cal.b;
veh.cal.ok = veh.cal.ok && all(isfinite([veh.cal.c(:); veh.cal.sig_rel(:); veh.cal.b(:)]));     % an axis the flight cannot tell (infinite uncertainty) is no calibration
if ~veh.cal.ok
    veh.off = [0; 0];
end
veh.ba = ba;
veh.sa = sa;
end
