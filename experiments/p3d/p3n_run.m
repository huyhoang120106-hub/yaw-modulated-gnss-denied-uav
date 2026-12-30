function p3n_run(part, nparts, tag, seeds, cfg)
%P3N_RUN Driver of S5 3D flights, one file per seed and flyer: results/p3n/<tag>_<flyer>_<seed>.mat (ticket T-M).
%   P3N_RUN(part, nparts, tag, seeds, cfg): seeds(part:nparts:end), each flown on its own segment of the set's table
%   (cfg.set 's3' default = data/s3_segments.csv; 's7' = data/s7, seeds 94001-94600; 's8' refused without data/s8/RELEASED; P3N_SEG_SET) by every flyer in cfg.flyers (default {'e3x0'}), mission mode 'flyer' only.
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
setname = 's3';
if isfield(cfg, 'set')
    setname = cfg.set;
end
S = p3n_seg_set(setname, root);                        % refuses an unknown or unreleased set (s8) before any file is read
assert(all(seeds(:) >= S.cfg.seeds(1) & seeds(:) <= S.cfg.seeds(2)), 'p3n_run:seed', ...
    'seed(s) %s have no segment: outside the %s range [%d %d]', mat2str(seeds(seeds < S.cfg.seeds(1) | seeds > S.cfg.seeds(2))), setname, S.cfg.seeds(1), S.cfg.seeds(2));
for ig = 1:numel(S.cfg.guards)                         % WQC (analysis/staged/env/WQC.md) and fly flag: refuse rejected segments
    gf = fullfile(S.dir, S.cfg.guards{ig});
    assert(exist(gf, 'file') == 2 || strcmp(setname, 's3'), 'p3n_run:qc', 'guard file %s is missing', gf);
    if exist(gf, 'file')
        Q = textscan(fileread(gf), '%f %f %f %f', 'Delimiter', ',', 'HeaderLines', 1);
        bad = intersect(seeds(:).', Q{1}(Q{4} == 0).');
        assert(isempty(bad), 'p3n_run:qc', 'segment(s) %s failed the guard %s', mat2str(bad), S.cfg.guards{ig});
    end
end
cache = struct();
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
    f = fullfile(od, sprintf('%s_%s_%d.mat', tag, fname, sd));
    if exist(f, 'file')
        continue;
    end
    [sr, Bk, cache] = p3n_seg_pick(S, sd, cache);
    sim = struct('mode', 'flyer', 'c', c);
    fn = fieldnames(cfg_sim);
    for j = 1:numel(fn)
        sim.(fn{j}) = cfg_sim.(fn{j});
    end
    assert(strcmp(sim.mode, 'flyer'), 'p3n_run:mode', 'judged flights fly on the flyer''s estimate');
    C0 = struct('p', pw, 'p3', p3, 'mp', mp, 'n3', n3, 'seg', struct('Bk', Bk, 'sr', sr), 'cfg', sim);
    t0 = tic;
    Rm = p3n_mission(C0, sd, fname);
    r = p3n_result(Rm, fname);
    r.seg_row = S.tab([S.tab.seed] == sd).row;      % row of the set's table (not the row inside a class file)
    r.cfg_sim = cfg_sim;
    r.commit = commit;
    r.wall = toc(t0);
    save(f, 'r', '-v7');
    fprintf('p3n %s %s seed %d: wall %.0f s\n', tag, fname, sd, r.wall);
end
end
