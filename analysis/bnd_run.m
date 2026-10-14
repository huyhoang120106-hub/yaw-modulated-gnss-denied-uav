function res = bnd_run(p, out_file, key_idx)
%BND_RUN WP1 cases A, B, C, E: nominal, linearisation, posterior CRB, Gramian.
%   res = BND_RUN(p, out_file, key_idx), p = params_default(). The cases of
%   BND_CASES are grouped by trajectory; key_idx selects trajectories (default
%   all), so the work can be split over processes and merged (BND_MERGE).
%   The result is saved to out_file after each trajectory (checkpoint; a run
%   with the same file resumes). Rank and CRB only: no Monte Carlo, no
%   estimator change, Gate 2 untouched. D and the prior sweep: BND_RUN_D.
%   res.cases{i} = BND_EVAL result; res.params = b; res.keys, res.key_idx.
b = bnd_params(p);
m = bnd_model_params(p, b);
C = bnd_cases(b);
keys = unique({C.key}, 'stable');
if nargin < 3 || isempty(key_idx)
    key_idx = 1:numel(keys);
end
res.params = b;
res.keys = keys;
res.key_idx = key_idx;
res.cases = {};
res.done = {};
if nargin >= 2 && ~isempty(out_file) && exist(out_file, 'file')
    S = load(out_file);
    if isfield(S.res, 'done')
        res = S.res;
        fprintf('Resuming %s: %d trajectories done.\n', out_file, numel(res.done));
    end
end
pre = [];
for ki = key_idx
    key = keys{ki};
    if any(strcmp(res.done, key))
        continue;
    end
    sel = find(strcmp({C.key}, key));
    t0 = tic;
    nom = bnd_nominal(p, b, C(sel(1)).traj, m);
    lin = bnd_linearize(nom, m, b, pre);
    if isempty(pre)
        pre = lin;
    end
    for i = sel
        res.cases{end+1} = bnd_eval(lin, nom, b, C(i));
        s = bnd_var(res.cases{end}, b.dwdt_decision, b.tau_wd);
        fprintf('%-18s tilt at +%gs: %6.2f / %6.2f mrad, feasible %d\n', C(i).name, b.T_metric, ...
            1e3*s.metric(1), 1e3*s.metric(2), nom.feas.ok);
    end
    res.done{end+1} = key;
    fprintf('trajectory %s: %.0f s\n', key, toc(t0));
    if nargin >= 2 && ~isempty(out_file)
        save(out_file, 'res', '-v7');
    end
end
end
