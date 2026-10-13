function s = phase2_summary(res)
%PHASE2_SUMMARY Statistics of a PHASE2_MONTE_CARLO result.
%   s = PHASE2_SUMMARY(res). For every configuration c and policy j,
%   s.config(c).policy(j) holds, at the report times q.t_report and the gate
%   time q.t_gate after t_loss (rows: report times, then the gate time):
%     tse, nse, fte    [rms, median, 95th percentile] over the runs [m]
%   and over time (log grid, time after t_loss in s.t):
%     tse_rms, nse_rms, fte_rms    rms over the runs
%     anees                        mean NEES over the runs (4 dof: p, v)
%     nees_frac                    fraction of log samples in q.gate.nees_window
%                                  with anees inside the two-sided chi^2 band
%     nees_frac_gnss               the same in q.gate.nees_window_gnss (GNSS phase)
%     ba_resid_rms                 rms of |b_a residual| at t_loss [m/s^2]
%   s.nees_band = [lo, hi] for N runs and 4 dof (q.gate.nees_conf).
p = res.params;
q = p.proto2d;
t_loss = p.outage.t_loss;
N = numel(res.seeds);
dof = 4;
alpha = 1 - q.gate.nees_conf;
s.N = N;
s.nees_band = 2*[gammaincinv(alpha/2, dof*N/2), gammaincinv(1 - alpha/2, dof*N/2)]/N;
s.t_eval = [q.t_report(:); q.t_gate];
for c = 1:numel(res.config)
    s.config(c).name = res.config(c).name;
    s.config(c).policies = res.config(c).policies;
    for j = 1:numel(res.config(c).runs)
        R = res.config(c).runs{j};
        t = R(1).t - t_loss;
        TSE = cat(1, R.tse);
        NSE = cat(1, R.nse);
        FTE = cat(1, R.fte);
        NEES = cat(1, R.nees);
        k = zeros(numel(s.t_eval), 1);
        for i = 1:numel(s.t_eval)
            k(i) = find(t >= s.t_eval(i) - 1e-9, 1, 'first');
        end
        ps.name = res.config(c).policies{j};
        ps.tse = stats(TSE(:, k));
        ps.nse = stats(NSE(:, k));
        ps.fte = stats(FTE(:, k));
        ps.tse_rms = sqrt(mean(TSE.^2, 1));
        ps.nse_rms = sqrt(mean(NSE.^2, 1));
        ps.fte_rms = sqrt(mean(FTE.^2, 1));
        ps.anees = mean(NEES, 1);
        w = t > q.gate.nees_window(1) + 1e-9 & t <= q.gate.nees_window(2) + 1e-9;
        inb = ps.anees >= s.nees_band(1) & ps.anees <= s.nees_band(2);
        ps.nees_frac = mean(inb(w));
        wg = t > q.gate.nees_window_gnss(1) + 1e-9 & t <= q.gate.nees_window_gnss(2) + 1e-9;
        ps.nees_frac_gnss = mean(inb(wg));
        ps.anees_mean_window = mean(ps.anees(w));
        B = cat(2, R.ba_resid_tloss);
        ps.ba_resid_rms = sqrt(mean(sum(B.^2, 1)));
        s.config(c).policy(j) = ps;
    end
end
s.t = t;
end

function m = stats(X)
% [rms, median, 95th percentile (nearest rank)] over the runs (rows), per column.
n = size(X, 1);
Xs = sort(X, 1);
m = [sqrt(mean(X.^2, 1)); median(X, 1); Xs(ceil(0.95*n), :)].';
end
