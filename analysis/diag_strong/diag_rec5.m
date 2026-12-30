function out = diag_rec5(part, nparts, seeds, flyers)
%DIAG_REC5 Diagnosis run rec5 (analysis/staged/env/REC5_criteria.md): E2 v5 flights of dev segments with the full sensor stream recorded from 130-140 s before the entry to 60 s after it.
%   DIAG_REC5(part, nparts, seeds, flyers): job PART flies the pairs P3N_PAIRS(seeds, flyers, part, nparts, 'pair') exactly as P3N_RUN does (set s3), with the two recording
%   shadows of analysis/diag_strong/shadow, and saves results/env/rec5_<flyer>_<seed>.mat: r (as P3N_RUN), rec. Never judged; dev seeds of V5_SEEDS only.
%   P = DIAG_REC5('paths'): puts the shadows on the path (used by the check of this tool) and returns the temporary folder to remove again.
%   rec: k0, F0 (the flyer before the step with sample k0), M (18 x n: k, gyro, acc, head, zb, zg, zv, zm; NaN = no sample), X (14 x m: k, truth p v q omega, 20 Hz), tr (1 Hz trace), ie, pl, wm, k_entry.
root = fileparts(fileparts(fileparts(mfilename('fullpath'))));
addpath(fullfile(root, 'checks'));
add_project_paths();
for d = {'wpr', 'wpn', 'p3d', 'p2'}
    addpath(fullfile(root, 'experiments', d{1}));
end
out = shadow_paths(root);
if ischar(part)
    return;
end
assert(all(ismember(seeds(:), v5_seeds())), 'diag_rec5:seed', 'rec5 flies dev segments of v5_seeds only');
p = params_default();
c = sk8_px4_params(p);
pw = wpn_sk8px4(p, wpr_params(p), c, 'WORST');
p3 = p3_sk8px4(p3_params(pw), c);
mp = p3_mission_params(pw, p3);
n3 = p3n_params(pw, p3);
S = p3n_seg_set('s3', root);
od = fullfile(root, 'results', 'env');
if ~exist(od, 'dir')
    mkdir(od);
end
pr = p3n_pairs(seeds, flyers, part, nparts, 'pair');
cache = struct();
for ip = 1:numel(pr.seed)
    sd = pr.seed(ip);
    f = fullfile(od, sprintf('rec5_%s_%d.mat', pr.flyer{ip}, sd));
    if exist(f, 'file')
        continue;
    end
    [sr, Bk, cache] = p3n_seg_pick(S, sd, cache);
    C0 = struct('p', pw, 'p3', p3, 'mp', mp, 'n3', n3, 'seg', struct('Bk', Bk, 'sr', sr), 'cfg', struct('mode', 'flyer', 'c', c));
    p3n_sensors('reset');
    p3n_flyer_step('reset');
    t0 = tic;
    Rm = p3n_mission(C0, sd, pr.flyer{ip});
    r = p3n_result(Rm, pr.flyer{ip});
    r.commit = getenv('GITHUB_SHA');
    r.wall = toc(t0);
    rec = pack(p3n_sensors('get'), p3n_flyer_step('get'), Rm, r);
    save(f, 'r', 'rec', '-v7');
    fprintf('rec5 %s seed %d: wall %.0f s, entered %d, record from %.0f s before the entry\n', pr.flyer{ip}, sd, r.wall, r.entered, rec.lead);
end
end

function rec = pack(q, snaps, Rm, r)
% cut the record to [oldest kept state, entry + 60 s]
dt = Rm.C.dt;
rec = struct('k0', NaN, 'F0', [], 'M', [], 'X', [], 'tr', Rm.S.tr, 'ie', Rm.C.D.ie, 'pl', Rm.C.pl, 'wm', Rm.C.wm, 'k_entry', NaN, 'lead', NaN);
if ~r.entered || isempty(snaps)
    return;
end
rec.k_entry = round(r.events.t_entry/dt);
rec.k0 = snaps{1}{1};
rec.F0 = snaps{1}{2};
rec.lead = (rec.k_entry - rec.k0)*dt;
hi = rec.k_entry + round(60/dt);                % NUMERIC: 60 s after the entry
rec.M = q.M(:, q.M(1, :) >= rec.k0 & q.M(1, :) <= hi);
rec.X = q.X(:, q.X(1, :) >= rec.k0 - 10 & q.X(1, :) <= hi);
end

function td = shadow_paths(root)
% the verbatim copies of the two repo functions under the names <f>_orig, in a temporary folder; the shadows in front of every other folder
td = tempname();
mkdir(td);
src = {fullfile('sensors', 'p3n_sensors.m'), fullfile('estimator', 'p3n_flyer_step.m')};
for i = 1:2
    [~, nm] = fileparts(src{i});
    t = fileread(fullfile(root, src{i}));
    hd = regexp(t, '^function [^\n]*', 'match', 'once');
    assert(~isempty(strfind(hd, [nm '('])), 'diag_rec5:orig', '%s: unexpected first line', nm); %#ok<STREMP>
    fid = fopen(fullfile(td, [nm '_orig.m']), 'w');
    fwrite(fid, [strrep(hd, [nm '('], [nm '_orig(']), t(numel(hd) + 1:end)]);
    fclose(fid);
end
addpath(td);
addpath(fullfile(root, 'analysis', 'diag_strong', 'shadow'), '-begin');
clear('p3n_sensors', 'p3n_flyer_step');
rehash();
end
