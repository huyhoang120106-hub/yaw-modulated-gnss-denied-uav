function p3n_run(part, nparts, tag, seeds, cfg)
%P3N_RUN Driver of S5 3D flights, one file per seed and flyer: results/p3n/<tag>_<flyer>_<seed>.mat (ticket T-M).
%   P3N_RUN(part, nparts, tag, seeds, cfg): seeds(part:nparts:end), each flown on its own segment of data/s3_segments.csv
%   (the table row with that seed) by every flyer in cfg.flyers (default {'e3x0'}), mission mode 'flyer' only.
%   cfg.c optional (default SK8_PX4_PARAMS); cfg.sim (optional, struct: setup cfg overrides, TEST ONLY); cfg.outdir
%   (default results/p3n); cfg.split 'seed' (default: job PART gets seeds(part:nparts:end) with every flyer) | 'pair' (the
%   (seed, flyer) pairs are split over the jobs, P3N_PAIRS; the GitHub mode p3n of sim.yml). Existing files are skipped.
%   The result file also holds r.cfg_sim (the setup overrides of this flight, an empty struct in a judged flight), r.commit
%   (GITHUB_SHA when set, else '') and r.wall. Workflow: .github/workflows/sim.yml mode p3n.
root = add_project_paths();
for d = {'wpr', 'wpn', 'p3d', 'p2'}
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
qcf = fullfile(root, 'data', 's3_qc.csv');               % WQC (analysis/staged/env/WQC.md): refuse rejected segments
if exist(qcf, 'file')
    Q = textscan(fileread(qcf), '%f %f %f %f', 'Delimiter', ',', 'HeaderLines', 1);
    bad = intersect(seeds(:).', Q{1}(Q{4} == 0).');
    assert(isempty(bad), 'p3n_run:qc', 'segment(s) %s failed wind QC (data/s3_qc.csv)', mat2str(bad));
end
split = 'seed';
if isfield(cfg, 'split')
    split = cfg.split;
end
pr = p3n_pairs(seeds, flyers, part, nparts, split);
cfg_sim = struct();
if isfield(cfg, 'sim')
    cfg_sim = cfg.sim;
end
commit = getenv('GITHUB_SHA');
for ip = 1:numel(pr.seed)
    sd = pr.seed(ip);
    fname = pr.flyer{ip};
    row = find([tab.seed] == sd);
    assert(numel(row) == 1, 'p3n_run:seed', 'seed %d has no segment in the table', sd);
    f = fullfile(od, sprintf('%s_%s_%d.mat', tag, fname, sd));
    if exist(f, 'file')
        continue;
    end
    sim = struct('mode', 'flyer', 'c', c);
    fn = fieldnames(cfg_sim);
    for j = 1:numel(fn)
        sim.(fn{j}) = cfg_sim.(fn{j});
    end
    assert(strcmp(sim.mode, 'flyer'), 'p3n_run:mode', 'judged flights fly on the flyer''s estimate');
    C0 = struct('p', pw, 'p3', p3, 'mp', mp, 'n3', n3, 'seg', struct('Bk', Bk, 'sr', tab(row)), 'cfg', sim);
    t0 = tic;
    Rm = p3n_mission(C0, sd, fname);
    r = p3n_result(Rm, fname);
    r.seg_row = tab(row).row;
    r.cfg_sim = cfg_sim;
    r.commit = commit;
    r.wall = toc(t0);
    save(f, 'r', '-v7');
    fprintf('p3n %s %s seed %d: wall %.0f s\n', tag, fname, sd, r.wall);
end
end
