function diag_l31_run(seed, fname, outdir, hz, stopafter)
% L31 diagnosis driver (analysis/staged/env/L31_diag.md; DIAGNOSIS ONLY, changes no repo code, dev seeds of data/s3_segments.csv only): one dev flight as P3N_RUN (set s3) with the recording shadow of p3n_flyer_step; saves r and the outage record.
root = fileparts(fileparts(fileparts(mfilename('fullpath'))));
cd(root); addpath(fullfile(root, 'checks'));
add_project_paths();   %#ok<*NOPRT>
for d = {'wpr', 'wpn', 'p3d', 'p2'}
    addpath(fullfile(root, 'experiments', d{1}));
end
addpath(fullfile(root, 'analysis', 'diag_l31', 'shadow'), '-begin');   % after every other addpath (the shadow must come first)
p0 = params_default();
c = sk8_px4_params(p0);
pw = wpn_sk8px4(p0, wpr_params(p0), c, 'WORST');
p3 = p3_sk8px4(p3_params(pw), c);
mp = p3_mission_params(pw, p3);
n3 = p3n_params(pw, p3);
if nargin > 3 && ~isempty(hz), n3.mis.horizon = hz; end   % L31: shorter final pass (only the first 90 s after the entry are read); no effect before the entry
S = p3n_seg_set('s3', root);
[sr, Bk, ~] = p3n_seg_pick(S, seed, struct());
sim = struct('mode', 'flyer', 'c', c);
if nargin > 4, sim.stop_after = stopafter; end   % TEST of this driver only
C0 = struct('p', pw, 'p3', p3, 'mp', mp, 'n3', n3, 'seg', struct('Bk', Bk, 'sr', sr), 'cfg', sim);
p3n_flyer_step('reset');
t0 = tic;
Rm = p3n_mission(C0, seed, fname);
r = p3n_result(Rm, fname);
rec = p3n_flyer_step('get');
r.wall = toc(t0);
save('-v7', fullfile(outdir, sprintf('l31_%s_%d.mat', fname, seed)), 'r', 'rec');
fprintf('l31 %s %d wall %.0f s, outages %d\n', fname, seed, r.wall, numel(rec));
end
