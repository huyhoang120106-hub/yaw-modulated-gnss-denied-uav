function T = e5x_table(matdir)
% E2v5 SMOKE table (analysis/staged/env/E2v5_design.md Section 9; DESCRIPTION ONLY): reads the files e5x_<flyer>_<seed>.mat that E5X_SMOKE wrote and prints, per flight,
% the horizontal velocity error |v_hat - v_true| [m/s] (truth read AFTER the flight from the 1 Hz record) and the horizontal position error [m] at 10 / 20 / 45 s after
% (a) the first GNSS loss t_loss and (b) the final entry t_entry (the start of the final GNSS-denied pass, the reference of the L31d tables), plus the 2-dof NEES of the
% velocity (flyer's own P) at the same times, the final-pass NEES60 and L20 (P3N_EXPORT_EVAL, read only), the mission flags and the maximum true tilt [deg].
% NUMERIC: times in s, errors in m/s and m, tilt in degrees.
root = fileparts(fileparts(fileparts(mfilename('fullpath'))));
cd(root); addpath(fullfile(root, 'checks')); add_project_paths();
for d = {'wpr', 'wpn', 'p3d', 'p2'}
    addpath(fullfile(root, 'experiments', d{1}));
end
xp = p3n_export_params();
fl = dir(fullfile(matdir, 'e5x_*.mat'));
T = struct('seed', {}, 'flyer', {}, 'ref', {}, 'ev', {}, 'ep', {}, 'nv', {}, 'nees60', {}, 'L20', {}, 'flags', {}, 'tilt', {}, 't_entry', {});
ts = [10 20 45];
fprintf('seed   flyer    entered regained out tilt[deg] t_entry | after t_loss: |ev| 10/20/45 [m/s]   |ep| 10/20/45 [m] | after t_entry: |ev| 10/20/45   |ep| 10/20/45   NEESv 10/20/45 | nees60  L20\n');
for i = 1:numel(fl)
    Z = load(fullfile(matdir, fl(i).name));
    r = Z.r; lg = Z.lg; m = lg.meta; ix = m.ix; s = lg.s; n = numel(s);
    tt = zeros(n, 1); ev = zeros(n, 1); ep = zeros(n, 1); nv = zeros(n, 1);
    for j = 1:n
        tt(j) = s{j}.k*m.dt - m.t_loss;
        e = s{j}.Fx(ix.nv) - s{j}.xt(4:6);
        ev(j) = norm(e(1:2));
        ep(j) = norm(s{j}.Fx(ix.np(1:2)) - s{j}.xt(1:2));
        nv(j) = e(1:2).'*(s{j}.P6(4:5, 4:5)\e(1:2));
    end
    o = r.mis.mr;
    q = struct('nees60', NaN, 'L', [NaN NaN]);
    te = NaN;
    if ~isempty(o)
        o = o(strcmp({o.leg}, 'nm'));
        te = o.t_entry - r.t_loss;
        q = p3n_export_eval(o.S.env, 1, te, [20 50], 'entry', xp);
    end
    row = NaN(2, 3); rowp = NaN(2, 3); rown = NaN(1, 3);
    for k = 1:3
        [dm, j] = min(abs(tt - ts(k)));
        if dm <= 0.6, row(1, k) = ev(j); rowp(1, k) = ep(j); end
        if ~isnan(te)
            [dm, j] = min(abs(tt - (te + ts(k))));
            if dm <= 0.6, row(2, k) = ev(j); rowp(2, k) = ep(j); rown(k) = nv(j); end
        end
    end
    k = numel(T) + 1;
    T(k) = struct('seed', r.seed, 'flyer', r.flyer, 'ref', {{'t_loss', 't_entry'}}, 'ev', row, 'ep', rowp, 'nv', rown, 'nees60', q.nees60, 'L20', q.L(1), ...
        'flags', [r.entered r.regained r.out], 'tilt', 180/pi*max(r.env.tilt), 't_entry', te);
    fprintf('%d %-8s %d %d %d %6.1f %7.1f | %5.2f %5.2f %5.2f  %6.1f %6.1f %6.1f | %5.2f %5.2f %5.2f  %6.1f %6.1f %6.1f  %6.2f %6.2f %6.2f | %6.2f %7.1f\n', r.seed, r.flyer, ...
        T(k).flags, T(k).tilt, te, row(1, :), rowp(1, :), row(2, :), rowp(2, :), rown, q.nees60, q.L(1));
end
end
