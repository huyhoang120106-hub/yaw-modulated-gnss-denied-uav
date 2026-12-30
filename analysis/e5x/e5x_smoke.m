function T = e5x_smoke(seeds, flyers, outdir)
% E2v5 SMOKE (analysis/staged/env/E2v5_design.md Section 9; DESCRIPTION ONLY, no criterion, no verdict): flies dev segments (set s3, seeds 92651-92800) with the
% named flyers in Octave or MATLAB and prints, per flight: mission ended (entered, regained, out), max true tilt [deg], the horizontal velocity error |v_hat - v_true|
% [m/s] at 10 / 20 / 45 s after the loss (truth read AFTER the flight from the 1 Hz record of analysis/e5x/shadow/p3n_log.m), the horizontal position NEES at the same
% times (2 dof) and the velocity NEES (2 dof, covariance block of the flyer), nees60 and L20 (P3N_EXPORT_EVAL, read only). Octave's RNG differs from MATLAB's (rand_stream.m):
% t_loss and noise draws are not those of any GitHub flight. Refuses seeds outside the dev set. Files: OUTDIR/e5x_<flyer>_<seed>.mat (r, lg), not committed.
% T: struct array with the printed numbers.
root = fileparts(fileparts(fileparts(mfilename('fullpath'))));
cd(root); addpath(fullfile(root, 'checks')); add_project_paths();
for d = {'wpr', 'wpn', 'p3d', 'p2'}
    addpath(fullfile(root, 'experiments', d{1}));
end
assert(all(seeds(:) >= 92651 & seeds(:) <= 92800), 'e5x_smoke:seed', 'E2v5 smoke flies dev seeds 92651-92800 only');
if nargin < 3 || isempty(outdir), outdir = fullfile(root, 'results', 'e5x'); end
if ~exist(outdir, 'dir'), mkdir(outdir); end
% the verbatim copy of the repo's p3n_log under the name p3n_log_orig, in a temp folder that goes before the repo's p3n_log only through the shadow
tmp = tempname; mkdir(tmp);
txt = fileread(fullfile(root, 'experiments', 'p3d', 'p3n_log.m'));
txt = regexprep(txt, '^function L = p3n_log\(L, S, C, what\)', 'function L = p3n_log_orig(L, S, C, what)', 'once');
fid = fopen(fullfile(tmp, 'p3n_log_orig.m'), 'w'); fwrite(fid, txt); fclose(fid);
addpath(tmp);
addpath(fullfile(root, 'analysis', 'e5x', 'shadow'), '-begin');
p0 = params_default();
c = sk8_px4_params(p0);
pw = wpn_sk8px4(p0, wpr_params(p0), c, 'WORST');
p3 = p3_sk8px4(p3_params(pw), c);
mp = p3_mission_params(pw, p3);
n3 = p3n_params(pw, p3);
S = p3n_seg_set('s3', root);
xp = p3n_export_params();
T = struct('seed', {}, 'flyer', {}, 'entered', {}, 'regained', {}, 'out', {}, 'tilt_max_deg', {}, 'ev10', {}, 'ev20', {}, 'ev45', {}, ...
    'nees_p10', {}, 'nees_p20', {}, 'nees_p45', {}, 'nees_v10', {}, 'nees_v20', {}, 'nees_v45', {}, 'nees60', {}, 'L20', {}, 't_entry', {}, 'wall', {});
cache = struct();
fprintf('seed   flyer     entered regained out tiltmax | |ev| 10/20/45 s [m/s] | NEESpos 10/20/45 | NEESvel 10/20/45 | nees60  L20[m]  t_entry wall[s]\n');
for sd = seeds(:).'
    [sr, Bk, cache] = p3n_seg_pick(S, sd, cache);
    for fl = flyers(:).'
        fname = fl{1};
        sim = struct('mode', 'flyer', 'c', c);
        C0 = struct('p', pw, 'p3', p3, 'mp', mp, 'n3', n3, 'seg', struct('Bk', Bk, 'sr', sr), 'cfg', sim);
        p3n_log('reset');
        t0 = tic;
        Rm = p3n_mission(C0, sd, fname);
        r = p3n_result(Rm, fname);
        lg = p3n_log('get');
        r.wall = toc(t0);
        save('-v7', fullfile(outdir, sprintf('e5x_%s_%d.mat', fname, sd)), 'r', 'lg');
        m = lg.meta; ix = m.ix; s = lg.s;
        tt = zeros(numel(s), 1); ev = zeros(numel(s), 2); nv = zeros(numel(s), 1);
        for i = 1:numel(s)
            tt(i) = s{i}.k*m.dt - m.t_loss;
            e = s{i}.Fx(ix.nv) - s{i}.xt(4:6);
            ev(i, :) = e(1:2).';
            Pv = s{i}.P6(4:5, 4:5);
            nv(i) = e(1:2).'*(Pv\e(1:2));
        end
        env = r.env;
        ts = [10 20 45];
        evn = NaN(1, 3); nvv = NaN(1, 3); npp = NaN(1, 3);
        for j = 1:3
            [dmin, i] = min(abs(tt - ts(j)));
            if dmin <= 0.6
                evn(j) = norm(ev(i, :)); nvv(j) = nv(i);
            end
            [dmin, i] = min(abs(env.t - ts(j)));
            if dmin <= 0.6
                Pp = [env.Pp(4, i) env.Pp(5, i); env.Pp(5, i) env.Pp(6, i)];
                e = env.ev(3:4, i);
                npp(j) = e.'*(Pp\e);
            end
        end
        o = r.mis.mr;
        q = struct('nees60', NaN, 'L', [NaN NaN]);
        te = NaN;
        if ~isempty(o)
            o = o(strcmp({o.leg}, 'nm'));
            te = o.t_entry - r.t_loss;
            q = p3n_export_eval(o.S.env, 1, te, [20 50], 'entry', xp);
        end
        k = numel(T) + 1;
        T(k) = struct('seed', sd, 'flyer', fname, 'entered', r.entered, 'regained', r.regained, 'out', r.out, 'tilt_max_deg', 180/pi*max(env.tilt), ...
            'ev10', evn(1), 'ev20', evn(2), 'ev45', evn(3), 'nees_p10', npp(1), 'nees_p20', npp(2), 'nees_p45', npp(3), 'nees_v10', nvv(1), 'nees_v20', nvv(2), ...
            'nees_v45', nvv(3), 'nees60', q.nees60, 'L20', q.L(1), 't_entry', te, 'wall', r.wall);
        fprintf('%d %-9s %d %d %d %6.1f | %5.2f %5.2f %5.2f | %6.2f %6.2f %6.2f | %6.2f %6.2f %6.2f | %6.2f %7.1f %6.1f %5.0f\n', sd, fname, r.entered, r.regained, r.out, ...
            T(k).tilt_max_deg, evn, npp, nvv, q.nees60, q.L(1), te, r.wall);
    end
end
rmpath(tmp);
end
