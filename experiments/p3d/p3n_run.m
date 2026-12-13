function p3n_run(part, nparts, tag, seeds, cfg)
%P3N_RUN Driver of S5 3D flights, one file per seed and flyer: results/p3n/<tag>_<flyer>_<seed>.mat (ticket T-M).
%   P3N_RUN(part, nparts, tag, seeds, cfg): seeds(part:nparts:end), each flown on its own segment of data/s3_segments.csv
%   (the table row with that seed) by every flyer in cfg.flyers (default {'e3x0'}), mission mode 'flyer' only.
%   cfg.c optional (default SK8_PX4_PARAMS); cfg.sim (optional, struct: setup cfg overrides, TEST ONLY); cfg.outdir
%   (default results/p3n). Existing files are skipped. Not run on GitHub by this ticket (workflow: item of Van hanh, S5g).
root = add_project_paths();
for d = {'wpr', 'wpn', 'p3d'}
    addpath(fullfile(root, 'experiments', d{1}));
end
if nargin < 5
    cfg = struct();
end
flyers = {'e3x0'};
if isfield(cfg, 'flyers')
    flyers = cfg.flyers;
end
od = fullfile(root, 'results', 'p3n');
if isfield(cfg, 'outdir')
    od = cfg.outdir;
end
if ~exist(od, 'dir')
    mkdir(od);
end
p0 = params_default();
c = sk8_px4_params(p0);
if isfield(cfg, 'c')
    c = cfg.c;
end
pw = wpn_sk8px4(p0, wpr_params(p0), c, 'WORST');
p3 = p3_sk8px4(p3_params(pw), c);
mp = p3_mission_params(pw, p3);
n3 = p3n_params(pw, p3);
tab = p3n_seg_table(fullfile(root, 'data', 's3_segments.csv'));
Bk = load(fullfile(root, 'data', 's3_wind.mat'));
seeds = seeds(part:nparts:end);
for sd = seeds(:).'
    row = find([tab.seed] == sd);
    assert(numel(row) == 1, 'p3n_run:seed', 'seed %d has no segment in the table', sd);
    for i = 1:numel(flyers)
        f = fullfile(od, sprintf('%s_%s_%d.mat', tag, flyers{i}, sd));
        if exist(f, 'file')
            continue;
        end
        sim = struct('mode', 'flyer', 'c', c);
        if isfield(cfg, 'sim')
            fn = fieldnames(cfg.sim);
            for j = 1:numel(fn)
                sim.(fn{j}) = cfg.sim.(fn{j});
            end
        end
        assert(strcmp(sim.mode, 'flyer'), 'p3n_run:mode', 'judged flights fly on the flyer''s estimate');
        C0 = struct('p', pw, 'p3', p3, 'mp', mp, 'n3', n3, 'seg', struct('Bk', Bk, 'sr', tab(row)), 'cfg', sim);
        t0 = tic;
        Rm = p3n_mission(C0, sd, flyers{i});
        r = struct('seed', sd, 'flyer', flyers{i}, 'events', Rm.events, 'geom', Rm.geom, 'regained', Rm.regained, ...
            'entered', Rm.entered, 'fallback', Rm.fallback, 'tr', Rm.S.tr, 'ntr', Rm.S.ntr, 'frac_sat', Rm.S.nsat/Rm.S.k, ...
            'frac_clamp', Rm.S.ncl/Rm.S.k, 'seg_row', tab(row).row, 'wall', toc(t0));
        save(f, 'r', '-v7');
        fprintf('p3n %s %s seed %d: wall %.0f s\n', tag, flyers{i}, sd, r.wall);
    end
end
end
