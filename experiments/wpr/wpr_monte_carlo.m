function res = wpr_monte_carlo(p, w, seeds, out_file)
%WPR_MONTE_CARLO WP-R Monte Carlo: WPR_SIMULATE and WPR_ESTIMATORS per seed.
%   res = WPR_MONTE_CARLO(p, w, seeds, out_file), seeds (default w.seeds). The
%   file (optional) is saved after every seed and a call with the same file
%   resumes. res.runs(i) per seed (CLAUDE.md rule 7):
%     seed, t, t_loss, x_true (23 x nl, estimator coordinates), events
%     (t_loss, yaw_triggers, retrodiction per estimator), params (IMU errors,
%     drag and gust draws), pcrb_Ppp (2 x 2 x nl), and per estimator name
%     est.(name): x_hat (n x nl), Ppp (2 x 2 x nl), P_diag (E0 only), past (cell),
%     time, t_trig, iter, runs_t; e1_diff.
%   res.names, res.w, res.params_hash (p.proto2d, p.imu: fixed for every seed).
if nargin < 3 || isempty(seeds)
    seeds = w.seeds;
end
res.names = {'E0', 'E1', 'E2', 'E3', 'E4', 'E5', 'E6', 'E0P2'};
res.w = w;
res.runs = struct([]);
if nargin >= 4 && ~isempty(out_file) && exist(out_file, 'file')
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
    E = wpr_estimators(D, p, w);
    r = struct();
    r.seed = sd;
    r.t = D.t;
    r.t_loss = p.outage.t_loss;
    r.x_true = D.xt;
    r.pcrb_Ppp = D.pcrb.Ppp;
    r.events.t_loss = p.outage.t_loss;
    r.events.yaw_triggers = p.outage.t_loss;
    r.params.imu = D.ie;
    r.params.u_drag = D.u_drag;
    r.params.u_gust = D.u_gust;
    r.params.D2_est = D.em.drag.D2;
    for i = 1:numel(res.names)
        nm = res.names{i};
        R = E.(nm);
        o = struct('x_hat', R.x, 'Ppp', R.Ppp, 'past', {R.past}, 'time', R.time, ...
            't_trig', R.t_trig, 'iter', zeros(1, 0), 'runs_t', zeros(1, 0));
        if isfield(R, 'iter')
            o.iter = R.iter;
        end
        if isfield(R, 'runs_t')
            o.runs_t = R.runs_t;
        end
        r.est.(nm) = o;
        r.events.retrodiction.(nm) = p.outage.t_loss + o.runs_t;
    end
    r.est.E0.P_diag = D.e0.Pd;
    r.e1_diff = E.E1.e1_diff;
    r.wall = toc(t0);
    if isempty(res.runs)
        res.runs = r;
    else
        res.runs(end + 1) = r;
    end
    fprintf('seed %d: %.0f s; E0 error at the eval times %s m\n', sd, r.wall, sprintf('%.1f ', err_at(r, w)));
    if nargin >= 4 && ~isempty(out_file)
        save(out_file, 'res', '-v7');
    end
end
end

function e = err_at(r, w)
% E0 current horizontal error at the eval times.
[jr, ~] = find(abs(r.t(:) - (r.t_loss + w.t_eval(:).')) < 1e-9);
d = r.est.E0.x_hat(1:2, jr) - r.x_true(1:2, jr);
e = sqrt(sum(d.^2, 1));
end
