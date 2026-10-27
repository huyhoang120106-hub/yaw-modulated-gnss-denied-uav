function wpn_run(dcase, part, nparts, methods, tag)
% (methods may be an options struct: methods, tag, net (results/<net>.mat), wind (CSV files))
%WPN_RUN WP-N test flights of one drag case (criterion): methods N0-N4, held-out seeds.
%   WPN_RUN(dcase, part, nparts), dcase 'main', 'Dm' or 'Dp' (n.drag_cases): seeds
%   n.seeds_test(part:nparts:end), network and DOB settings from results/wpn_net.mat
%   (WPN_TRAIN). Writes results/wpn_test_<dcase>_part<part>.mat (runs: WPN_SIMULATE
%   outputs, CLAUDE.md rule 7) after every seed; a call with the same file resumes.
%   WPN_RUN(dcase, part, nparts, methods, tag): other methods (exploratory ablations
%   N1c, N4c) into results/wpn_<tag>_<dcase>_part<part>.mat.
%   WPN_RUN(dcase, part, nparts, o), o a struct (WP-N diagnostic): o.methods, o.tag,
%   o.net (network file name in results/, default 'wpn_net'), o.wind (cell of measured
%   wind CSV files, WPN_WIND_DATA; default: the Dryden test).
root = add_project_paths();
for d = {'wpr', 'wps', 'wpn'}
    addpath(fullfile(root, 'experiments', d{1}));
end
p = params_default();
w = wpr_params(p);
n = wpn_params(p);
o = struct('methods', {n.methods}, 'tag', 'test', 'net', 'wpn_net', 'wind', {{}});
if nargin >= 4 && isstruct(methods)
    fo = fieldnames(methods);
    for i = 1:numel(fo)
        o.(fo{i}) = methods.(fo{i});
    end
elseif nargin >= 4
    o.methods = methods;
    o.tag = tag;
end
tag = o.tag;
L = load(fullfile(root, 'results', [o.net '.mat']));
M = L.M;
opt.methods = o.methods;
if ~isempty(o.wind)
    opt.wind_data = wpn_wind_data(o.wind);
end
opt.nn = struct('net', M.net, 'bound', M.bound, 'R', M.R_N);
if isfield(M, 'idx')
    opt.nn.idx = M.idx;
end
opt.dob = struct('omega', M.omega_d, 'R', M.R_D);
opt.drag_u = n.drag_u(strcmp(n.drag_cases, dcase));
seeds = n.seeds_test(part:nparts:end);
f = fullfile(root, 'results', sprintf('wpn_%s_%s_part%d.mat', tag, dcase, part));
runs = struct([]);
if exist(f, 'file')
    S = load(f);
    runs = S.runs;
end
for sd = seeds(:).'
    if ~isempty(runs) && any([runs.seed] == sd)
        continue;
    end
    t0 = tic;
    out = wpn_simulate(p, w, n, sd, 'test', opt);
    out.drag_case = dcase;
    out.wall = toc(t0);
    if isempty(runs)
        runs = out;
    else
        runs(end + 1) = out; %#ok<AGROW>
    end
    save(f, 'runs', '-v7');
    fprintf('%s seed %d: %.0f s\n', dcase, sd, out.wall);
end
end
