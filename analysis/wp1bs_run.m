function res = wp1bs_run(p, out_file, unit_idx, units_file)
%WP1BS_RUN WP1b-sourced: position PCRB per platform x IMU level x trajectory x external aid.
%   res = WP1BS_RUN(p, out_file, unit_idx), p = params_default(). Units are
%   (platform, trajectory) pairs (WP1BS_UNITS); unit_idx selects some (default
%   all) so the work can be split and merged (WP1BS_MERGE). units_file (optional)
%   holds U = WP1BS_UNITS(p, s) computed once (the trajectory search is slow); it
%   is written if missing. The file is saved after
%   each unit and a run with the same file resumes. Criterion unchanged
%   (decision_criterion_wp1b.md); settings and sources in WP1BS_PARAMS.
%   For each unit: nominal and Jacobians of that platform (WP1BS_MODEL_PARAMS), then
%   WP1BS_PCRB for every IMU level and aid of WP1BS_CONFIGS. res.rows(i):
%   plat, imu, traj, aid ('none', 'uplink', 'uwb'), uplink, range, coh, pos,
%   tilt, ser (WP1B_SERIES), feas, cost, external, n_uwb.
s = wp1bs_params(p);
w = s.w;
b = w.b;
if nargin >= 4 && ~isempty(units_file) && exist(units_file, 'file')
    SU = load(units_file);
    U = SU.U;
else
    U = wp1bs_units(p, s);
    if nargin >= 4 && ~isempty(units_file)
        save(units_file, 'U', '-v7');
    end
end
if nargin < 3 || isempty(unit_idx)
    unit_idx = 1:numel(U);
end
res.params = s;
res.units = U;
res.rows = struct('plat', {}, 'imu', {}, 'traj', {}, 'aid', {}, 'uplink', {}, 'range', {}, 'coh', {}, ...
    'pos', {}, 'tilt', {}, 'ser', {}, 'feas', {}, 'cost', {}, 'external', {}, 'n_uwb', {});
res.done = {};
if nargin >= 2 && ~isempty(out_file) && exist(out_file, 'file')
    S = load(out_file);
    res = S.res;
    fprintf('Resuming %s: %d units done.\n', out_file, numel(res.done));
end
pre = struct();
for ui = unit_idx
    u = U(ui);
    if any(strcmp(res.done, u.name))
        continue;
    end
    t0 = tic;
    pl = s.plat(strcmp({s.plat.name}, u.plat));
    m = wp1bs_model_params(p, b, pl);
    bt = b;
    bt.traj.V = u.traj.V;
    bt.traj.R = u.traj.R;
    nom = bnd_nominal(p, bt, u.traj.cs, m);
    key = ['k', u.plat];
    pr = [];
    if isfield(pre, key)
        pr = pre.(key);
    end
    lin = bnd_linearize(nom, m, bt, pr);
    pre.(key) = lin;
    k0 = find(lin.t >= b.t_loss - 1e-9, 1, 'first');
    C = wp1bs_configs(s, u);
    for c = C
        o = bnd_opt(bt);
        o.uplink = c.uplink;
        coh = [];
        if strcmp(c.coh, 'iec')
            coh = struct('model', 'iec', 'a', s.iec_a, 'b', s.iec_b, 'Lc', s.iec_Lc);
        end
        o.uplink_extra_var = wp1b_uplink_range(w, c.range, coh);
        uwb = [];
        if strcmp(c.aid, 'uwb')
            uwb.a = nom.x(1:3, k0) + [c.range*s.uwb_dir; p.wind.altitude];
            uwb.sigma = s.uwb_sigma;
            uwb.every = s.uwb_every;
            uwb.rmax = s.uwb_rmax;
        end
        rr = wp1bs_pcrb(lin, nom, bt, o, c.imu, uwb);
        sm = bnd_summary(rr, nom, bt);
        row.plat = u.plat;
        row.imu = c.imu_name;
        row.traj = u.traj.name;
        row.aid = c.aid;
        row.uplink = NaN;
        if ~isempty(c.uplink)
            row.uplink = c.uplink;
        end
        row.range = c.range;
        row.coh = c.coh;
        row.pos = sm.pos;
        row.tilt = sm.metric;
        row.ser = wp1b_series(rr, bt);
        row.feas = nom.feas;
        row.cost = nom.cost;
        row.external = ~strcmp(c.aid, 'none');
        row.n_uwb = rr.n_uwb;
        res.rows(end+1) = row;
        if strcmp(c.aid, 'none')
            fprintf('%-28s %-7s no aid: pos %5.1f / %5.1f m, tilt %.2f mrad\n', u.name, c.imu_name, sm.pos, 1e3*sm.metric(1));
        end
    end
    res.done{end+1} = u.name;
    fprintf('unit %s: %.0f s\n', u.name, toc(t0));
    if nargin >= 2 && ~isempty(out_file)
        save(out_file, 'res', '-v7');
    end
end
end
