function res = wpc2_monte_carlo(p, w, c2, scenario, names, seeds, out_file, with_tm)
%WPC2_MONTE_CARLO WP-C2 runs of one truth scenario: data, E0, truth-model PCRB, variants.
%   res = WPC2_MONTE_CARLO(p, w, c2, scenario, names, seeds, out_file, with_tm)
%   scenario as WPC2_SCENARIO; names as WPC2_ESTIMATORS; with_tm (default true)
%   computes the truth-model PCRB (WPC_TM_PCRB). The file is saved after every
%   seed and a call with the same file resumes. res.runs(i) (CLAUDE.md rule 7):
%   seed, t, t_loss, x_true, tm_Ppp, events, params, est.E0 and est.(variant) =
%   x_hat, P_diag, Ppp, time.
if nargin < 8
    with_tm = true;
end
[p, w] = wpc2_scenario(p, w, c2, scenario);
res.scenario = scenario;
res.names = cellfun(@(s) strrep(s, '+', '_'), names, 'UniformOutput', false);
res.runs = struct([]);
if nargin >= 7 && ~isempty(out_file) && exist(out_file, 'file')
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
    r = struct();
    r.seed = sd;
    r.t = D.t;
    r.t_loss = p.outage.t_loss;
    r.x_true = D.xt;
    r.tm_Ppp = [];
    if with_tm
        B = wpc_tm_pcrb(D, p, w);
        r.tm_Ppp = B.Ppp;
    end
    r.events = struct('t_loss', p.outage.t_loss, 'yaw_triggers', p.outage.t_loss, 'retrodiction', []);
    if isfield(w, 'pre_sweep_start')
        r.events.yaw_triggers = w.pre_sweep_start;
    end
    r.params = struct('imu', D.ie, 'u_drag', D.u_drag, 'u_gust', D.u_gust, 'D2_est', D.em.drag.D2);
    r.est.E0 = struct('x_hat', D.e0.x, 'P_diag', D.e0.Pd, 'Ppp', D.e0.Ppp, 'time', D.e0.time);
    E = wpc2_estimators(D, p, w, c2, names);
    for i = 1:numel(res.names)
        o = E.(res.names{i});
        r.est.(res.names{i}) = struct('x_hat', o.x, 'P_diag', o.Pd, 'Ppp', o.Ppp, 'time', o.time);
    end
    r.wall = toc(t0);
    if isempty(res.runs)
        res.runs = r;
    else
        res.runs(end + 1) = r;
    end
    fprintf('%s seed %d: %.0f s\n', scenario, sd, r.wall);
    if nargin >= 7 && ~isempty(out_file)
        save(out_file, 'res', '-v7');
    end
end
end
