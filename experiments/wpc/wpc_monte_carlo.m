function res = wpc_monte_carlo(p, w, c, seeds, out_file)
%WPC_MONTE_CARLO WP-C per seed: WPR_SIMULATE, the truth-model PCRB, A1-A3 and OC variants.
%   res = WPC_MONTE_CARLO(p, w, c, seeds, out_file), seeds default c.seeds; the
%   file (optional) is saved after every seed and a call with the same file
%   resumes. res.runs(i) (CLAUDE.md rule 7): seed, t, t_loss, x_true (23 x nl),
%   tm_Ppp (truth-model PCRB, 2 x 2 x nl), tm_Pd (40 x nl), pcrb_Ppp (WP-R PCRB),
%   events, params, est.(name) = x_hat, P_diag, Ppp, time, dc.
if nargin < 4 || isempty(seeds)
    seeds = c.seeds;
end
res.names = c.names;
res.c = c;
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
    B = wpc_tm_pcrb(D, p, w);
    E = wpc_estimators(D, p, w, c);
    r = struct();
    r.seed = sd;
    r.t = D.t;
    r.t_loss = p.outage.t_loss;
    r.x_true = D.xt;
    r.tm_Ppp = B.Ppp;
    r.tm_Pd = B.Pd;
    r.pcrb_Ppp = D.pcrb.Ppp;
    r.events = struct('t_loss', p.outage.t_loss, 'yaw_triggers', p.outage.t_loss, 'retrodiction', []);
    r.params = struct('imu', D.ie, 'u_drag', D.u_drag, 'u_gust', D.u_gust, 'D2_est', D.em.drag.D2);
    for i = 1:numel(c.names)
        nm = c.names{i};
        o = E.(nm);
        r.est.(nm) = struct('x_hat', o.x, 'P_diag', o.Pd, 'Ppp', o.Ppp, 'time', o.time, 'dc', o.dc);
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
