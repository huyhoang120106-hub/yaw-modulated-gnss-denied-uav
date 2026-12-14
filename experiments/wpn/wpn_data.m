function wpn_data(set, part, nparts)
%WPN_DATA Training / validation flights of WP-N, each flown with and without wind.
%   WPN_DATA(set, part, nparts), set 'train' or 'val': seeds n.seeds_<set>(part:nparts:end);
%   writes results/wpn_data_<set>_part<part>.mat (runs: struct array with seed, log of the
%   wind flight, th0 = commanded tilt of the zero-wind flight, params) after every seed;
%   a call with the same file resumes.
root = add_project_paths();
for d = {'wpr', 'wps', 'wpn'}
    addpath(fullfile(root, 'experiments', d{1}));
end
p = params_default();
w = wpr_params(p);
n = wpn_params(p);
seeds = n.(['seeds_' set]);
seeds = seeds(part:nparts:end);
f = fullfile(root, 'results', sprintf('wpn_data_%s_part%d.mat', set, part));
runs = struct([]);
if exist(f, 'file')
    L = load(f);
    runs = L.runs;
end
for sd = seeds(:).'
    if ~isempty(runs) && any([runs.seed] == sd)
        continue;
    end
    t0 = tic;
    a = wpn_simulate(p, w, n, sd, 'train', struct());
    b = wpn_simulate(p, w, n, sd, 'train', struct('wind_off', true));
    r = struct('seed', sd, 'log', a.log, 'th0', b.log.th_cmd, 'params', a.params, 't_loss', a.t_loss, 'wall', toc(t0));
    if isempty(runs)
        runs = r;
    else
        runs(end + 1) = r; %#ok<AGROW>
    end
    save(f, 'runs', '-v7');
    fprintf('%s seed %d: %.0f s\n', set, sd, r.wall);
end
end
