function diag_l31b_run(seed, fname, outdir, hz, t_loss, dseed)
% L31b diagnosis (analysis/staged/env/L31b_diag.md; DIAGNOSIS ONLY, changes no repo code): one S7 calibration segment (seeds 94001-94600 only) flown as P3N_RUN
% (set s7) with two recording shadows (p3n_flyer_step: sensor stream of each outage; p3n_log: truth + full estimate state at 1 Hz). Saves r, rec (outages), lg (1 Hz record).
% hz (optional): final-pass length [s] (n3.mis.horizon), no effect before the entry. Truth is read only from the record, after the flight.
% t_loss (optional, [s]): the loss time of the MATLAB (GitHub) flight of this seed, taken from s7_flights.csv (cfg.t_loss of P3N_SETUP, TEST ONLY there, here a diagnosis):
%   Octave's RAND_STREAM gives other numbers than MATLAB's for the same seed (rand_stream.m: 'the two platforms give different numbers'), so a seed re-flown in Octave
%   has another loss time and another noise realisation; the measured wind segment (data, 1:1 in time) is the same, so fixing t_loss puts the final pass in the same wind.
% dseed (optional): seed of the noise draws (default: the segment seed); the wind segment is always that of 'seed'.
root = fileparts(fileparts(fileparts(mfilename('fullpath'))));
cd(root); addpath(fullfile(root, 'checks'));
add_project_paths();   %#ok<*NOPRT>
for d = {'wpr', 'wpn', 'p3d', 'p2'}
    addpath(fullfile(root, 'experiments', d{1}));
end
addpath(fullfile(root, 'analysis', 'diag_l31', 'shadow'), '-begin');   % after every other addpath (the shadows must come first)
assert(seed >= 94001 && seed <= 94600, 'diag_l31b_run:seed', 'L31b flies calibration seeds 94001-94600 only');
p0 = params_default();
c = sk8_px4_params(p0);
pw = wpn_sk8px4(p0, wpr_params(p0), c, 'WORST');
p3 = p3_sk8px4(p3_params(pw), c);
mp = p3_mission_params(pw, p3);
n3 = p3n_params(pw, p3);
if nargin > 3 && ~isempty(hz), n3.mis.horizon = hz; end
S = p3n_seg_set('s7', root);
[sr, Bk, ~] = p3n_seg_pick(S, seed, struct());
sim = struct('mode', 'flyer', 'c', c);
if nargin > 4 && ~isempty(t_loss), sim.t_loss = t_loss; end
if nargin < 6 || isempty(dseed), dseed = seed; end
C0 = struct('p', pw, 'p3', p3, 'mp', mp, 'n3', n3, 'seg', struct('Bk', Bk, 'sr', sr), 'cfg', sim);
p3n_flyer_step('reset');
p3n_log('reset');
t0 = tic;
Rm = p3n_mission(C0, dseed, fname);
r = p3n_result(Rm, fname);
rec = p3n_flyer_step('get');
lg = p3n_log('get');
r.wall = toc(t0);
save('-v7', fullfile(outdir, sprintf('l31b_%s_%d_d%d.mat', fname, seed, dseed)), 'r', 'rec', 'lg');
fprintf('l31b %s %d wall %.0f s, outages %d, samples %d\n', fname, seed, r.wall, numel(rec), numel(lg.s));
end
