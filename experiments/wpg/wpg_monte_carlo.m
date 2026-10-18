function res = wpg_monte_carlo(p, w, g, seeds, out_file)
%WPG_MONTE_CARLO WP-G Monte Carlo: WPR_SIMULATE and WPG_ESTIMATORS per seed.
%   res = WPG_MONTE_CARLO(p, w, g, seeds, out_file), seeds default g.seeds; the
%   file (optional) is saved after every seed and a call with the same file
%   resumes. res.runs(i) (CLAUDE.md rule 7): seed, t, t_loss, x_true (23 x nl),
%   pcrb_Ppp, events (t_loss, yaw_triggers, retrodiction = [] : none in WP-G),
%   params (IMU errors, drag and gust draws), est.(name) = x_hat, P_diag, Ppp, time.
if nargin < 4 || isempty(seeds)
    seeds = g.seeds;
end
res.names = g.names;
res.g = g;
res.w = w;
res.runs = struct([]);
if nargin >= 5 && ~isempty(out_file) && exist(out_file, 'file')
    S = load(out_file);
    res = S.res;
    fprintf('Resuming %s: %d seeds done.\n', out_file, numel(res.runs));
end
for sd = seeds(:).'
    if ~isempty(res.runs) && any([res.runs.seed] == sd)
        continue;
    end
    t0 = tic;
    D = wpr_simulate(p, w, sd);
    E = wpg_estimators(D, p, w, g);
    r = struct();
    r.seed = sd;
    r.t = D.t;
    r.t_loss = p.outage.t_loss;
    r.x_true = D.xt;
    r.pcrb_Ppp = D.pcrb.Ppp;
    r.events = struct('t_loss', p.outage.t_loss, 'yaw_triggers', p.outage.t_loss, 'retrodiction', []);
    r.params = struct('imu', D.ie, 'u_drag', D.u_drag, 'u_gust', D.u_gust, 'D2_est', D.em.drag.D2);
    for i = 1:numel(g.names)
        nm = g.names{i};
        o = E.(nm);
        r.est.(nm) = struct('x_hat', o.x, 'P_diag', o.Pd, 'Ppp', o.Ppp, 'time', o.time);
    end
    r.wall = toc(t0);
    if isempty(res.runs)
        res.runs = r;
    else
        res.runs(end + 1) = r;
    end
    fprintf('seed %d: %.0f s\n', sd, r.wall);
    if nargin >= 5 && ~isempty(out_file)
        save(out_file, 'res', '-v7');
    end
end
end
