function diag_l31d_repro(matdir, outcsv)
% L31d diagnosis (analysis/staged/env/L31d_diag.md) part 1: reproduction check. For every l31d_<flyer>_<seed>.mat of MATDIR writes seed, flyer, t_loss, t_entry, L20, L50 (as P3N_EXPORT
% with dref 'entry': the repo's P3N_EXPORT_EVAL called read-only on the flight's own env log, W 20 and 50) to OUTCSV, to be compared with s7_flights.csv / s7_features.csv by py/l31d_repro.py.
root = fileparts(fileparts(fileparts(mfilename('fullpath'))));
cd(root); addpath(fullfile(root, 'checks')); add_project_paths();
for d = {'wpr', 'wpn', 'p3d', 'p2'}
    addpath(fullfile(root, 'experiments', d{1}));
end
xp = p3n_export_params();
fl = dir(fullfile(matdir, 'l31d_*.mat'));
fid = fopen(outcsv, 'w'); fprintf(fid, 'seed,flyer,t_loss,t_entry,L20,L50,entered,r95,nees60,frac_sat\n');
for i = 1:numel(fl)
    Z = load(fullfile(matdir, fl(i).name));
    o = Z.r.mis.mr(strcmp({Z.r.mis.mr.leg}, 'nm')); e = o.S.env; te = o.t_entry - Z.r.t_loss;
    jj = find(strcmp(Z.r.bank, Z.r.flyer), 1);
    q = p3n_export_eval(e, jj, te, [20 50], 'entry', xp);
    fprintf(fid, '%d,%s,%.6f,%.6f,%.6g,%.6g,%d,%.6g,%.6g,%.6g\n', Z.r.seed, Z.r.flyer, Z.r.t_loss, Z.r.events.t_entry, q.L(1), q.L(2), o.entered, q.r95, q.nees60, Z.r.frac_sat);
end
fclose(fid);
end
