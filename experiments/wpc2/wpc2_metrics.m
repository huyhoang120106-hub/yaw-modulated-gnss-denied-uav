function r = wpc2_metrics(res, nm, c)
%WPC2_METRICS WP-C metrics of one estimator in one WP-C2 scenario result.
%   r = WPC2_METRICS(res, nm, c), res from WPC2_MONTE_CARLO / WPR_MERGE, nm the
%   estimator field, c = WPC_PARAMS. Against the scenario's own E0 and
%   truth-model PCRB: nees_frac, nees (at t_eval), nees_eval (N x 2, per seed),
%   med, rms, red (vs E0), gap (vs truth-model PCRB, NaN without it), ba_abs,
%   ba_sig (medians at t_loss), c_nees, c_gap, c_err, success, time.
R = res.runs;
N = numel(R);
ix = wpr_index();
t = R(1).t;
jloss = find(abs(t - R(1).t_loss) < 1e-9);
ne = numel(c.t_eval);
jl = zeros(1, ne);
for i = 1:ne
    jl(i) = find(abs(t - (R(1).t_loss + c.t_eval(i))) < 1e-9);
end
jw = find(t > R(1).t_loss + c.nees_window(1) + 1e-9 & t <= R(1).t_loss + c.nees_window(2) + 1e-9);
nees = zeros(N, numel(t));
e = zeros(N, ne);
e0 = zeros(N, ne);
ba = zeros(N, 2);
tm = NaN(N, ne);
tf = zeros(N, 1);
for s = 1:N
    o = R(s).est.(nm);
    d = o.x_hat(1:2, :) - R(s).x_true(1:2, :);
    for j = 1:numel(t)
        nees(s, j) = d(:, j).'*(o.Ppp(:, :, j)\d(:, j));
    end
    e(s, :) = sqrt(sum(d(:, jl).^2, 1));
    d0 = R(s).est.E0.x_hat(1:2, jl) - R(s).x_true(1:2, jl);
    e0(s, :) = sqrt(sum(d0.^2, 1));
    db = o.x_hat(ix.ba, jloss) - R(s).x_true(ix.ba, jloss);
    ba(s, :) = [norm(db), norm(db)/sqrt(sum(o.P_diag(ix.ba, jloss)))];
    if ~isempty(R(s).tm_Ppp)
        for i = 1:ne
            tm(s, i) = trace(R(s).tm_Ppp(:, :, jl(i)));
        end
    end
    tf(s) = o.time;
end
mn = mean(nees, 1);
r.nees_frac = mean(mn(jw) >= c.nees_band(1) & mn(jw) <= c.nees_band(2));
r.nees = mn(jl);
r.nees_eval = nees(:, jl);
r.e = e;
r.med = median(e, 1);
r.rms = sqrt(mean(e.^2, 1));
r.med0 = median(e0, 1);
r.red = 1 - r.med./r.med0;
r.tm_pcrb = sqrt(mean(tm, 1));
r.gap = (r.rms - r.tm_pcrb)./r.tm_pcrb;
r.ba_abs = median(ba(:, 1));
r.ba_sig = median(ba(:, 2));
r.c_nees = r.nees_frac >= c.nees_frac_min;
r.c_gap = all(r.gap <= c.gap_max);
r.c_err = all(r.red >= c.err_red_min);
r.success = r.c_nees && r.c_gap && r.c_err;
r.time = median(tf);
r.N = N;
end
