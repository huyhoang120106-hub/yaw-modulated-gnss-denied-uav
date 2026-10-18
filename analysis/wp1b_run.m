function res = wp1b_run(p, out_file, traj_idx)
%WP1B_RUN WP1b: position PCRB over gyro drift x trajectory x uplink x range (no Monte Carlo).
%   res = WP1B_RUN(p, out_file, traj_idx), p = params_default(). Trajectories
%   (WP1B_TRAJECTORIES): A0 hover, M2-60, M2-120 (references), and the nose-forward
%   circle, figure-eight (WP1B_SELECT_TRAJ) and aggressive curve. For each, the
%   decision variant of BND_PCRB (dw/dt = b.dwdt_decision, tau_wd = b.tau_wd) for
%   q_bg x w.qbg_scale, without uplink and with the uplink for every accuracy in
%   w.uplink_sigma and range in w.range (WP1B_UPLINK_RANGE). traj_idx selects
%   trajectories (default all), so the work can be split and merged (WP1B_MERGE);
%   the file is saved after each trajectory and a run with the same file resumes.
%   res.rows(i): traj, q_scale, uplink (NaN = none), range, pos (at w.T_report),
%   tilt (larger / smaller at t_loss + b.T_metric), feas, cost, external, ser
%   (position PCRB series, WP1B_SERIES, for T_safe).
w = wp1b_params(p);
b = w.b;
m = bnd_model_params(p, b);
T = wp1b_trajectories(p, w, m);
if nargin < 3 || isempty(traj_idx)
    traj_idx = 1:numel(T);
end
res.params = w;
res.traj = T;
res.rows = struct('traj', {}, 'q_scale', {}, 'uplink', {}, 'range', {}, 'pos', {}, 'tilt', {}, ...
    'feas', {}, 'cost', {}, 'external', {}, 'ser', {});
res.done = {};
if nargin >= 2 && ~isempty(out_file) && exist(out_file, 'file')
    S = load(out_file);
    res = S.res;
    fprintf('Resuming %s: %d trajectories done.\n', out_file, numel(res.done));
end
up = {[], 0};
for su = w.uplink_sigma
    for r = w.range
        up(end+1, :) = {su, r}; %#ok<AGROW>
    end
end
pre = [];
for ti = traj_idx
    t = T(ti);
    if any(strcmp(res.done, t.name))
        continue;
    end
    t0 = tic;
    bt = b;
    bt.traj.V = t.V;
    bt.traj.R = t.R;
    nom = bnd_nominal(p, bt, t.cs, m);
    lin = bnd_linearize(nom, m, bt, pre);
    pre = lin;
    for q = w.qbg_scale
        bq = bt;
        bq.q_bg = q*b.q_bg;
        for k = 1:size(up, 1)
            o = bnd_opt(bq);
            o.uplink = up{k, 1};
            o.uplink_extra_var = wp1b_uplink_range(w, up{k, 2});
            rr = bnd_pcrb(lin, nom, bq, o);
            s = bnd_summary(rr, nom, bq);
            row.traj = t.name;
            row.q_scale = q;
            row.uplink = NaN;
            if ~isempty(up{k, 1})
                row.uplink = up{k, 1};
            end
            row.range = up{k, 2};
            row.pos = s.pos;
            row.tilt = s.metric;
            row.feas = nom.feas;
            row.cost = nom.cost;
            row.external = ~isempty(up{k, 1});
            row.ser = wp1b_series(rr, bq);
            res.rows(end+1) = row;
        end
        fprintf('%-18s q_bg x %-4g  no uplink: pos %5.1f / %5.1f m, tilt %.2f mrad\n', t.name, q, ...
            res.rows(end - size(up, 1) + 1).pos, 1e3*res.rows(end - size(up, 1) + 1).tilt(1));
    end
    res.done{end+1} = t.name;
    fprintf('trajectory %s: %.0f s\n', t.name, toc(t0));
    if nargin >= 2 && ~isempty(out_file)
        save(out_file, 'res', '-v7');
    end
end
end
