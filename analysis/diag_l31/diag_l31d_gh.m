function diag_l31d_gh(part, nparts, seeds, flyers)
% L31d DIAGNOSIS ON GITHUB (user 2026-12-21: "Bay 18 chuyến chẩn đoán"; analysis/staged/env/L31b_diag.md): re-flies chosen S7
% calibration flights (seeds 94001-94600 only) in MATLAB, so the noise draws are those of the S7 flight (Octave's differ), with the
% two recording shadows of analysis/diag_l31/shadow (DIAGNOSIS_L31B_RUN). Changes no repo code, no criteria, no S7_calib.json; the
% files are diagnosis records, never judged. Job PART flies the (seed, flyer) pairs P3N_PAIRS(seeds, flyers, part, nparts, 'pair').
% Output: results/env/l31d_<flyer>_<seed>.mat with r (as P3N_RUN, r.wall set), rec (outage sensor streams), lg (1 Hz truth + estimate).
root = fileparts(fileparts(fileparts(mfilename('fullpath'))));
assert(all(seeds(:) >= 94001 & seeds(:) <= 94600), 'diag_l31d_gh:seed', 'L31d flies S7 calibration seeds only');
st = system(sprintf('cd "%s" && sh analysis/diag_l31/shadow/make_orig.sh', root));   % the verbatim copies the shadows call
assert(st == 0, 'diag_l31d_gh:orig', 'make_orig.sh failed');
addpath(fullfile(root, 'analysis', 'diag_l31'));
addpath(fullfile(root, 'experiments', 'p3d'));
od = fullfile(root, 'results', 'env');
if ~exist(od, 'dir'), mkdir(od); end
pr = p3n_pairs(seeds, flyers, part, nparts, 'pair');
for ip = 1:numel(pr.seed)
    sd = pr.seed(ip); fl = pr.flyer{ip};
    f = fullfile(od, sprintf('l31d_%s_%d.mat', fl, sd));
    if exist(f, 'file'), continue; end
    tmp = tempname; mkdir(tmp);
    diag_l31b_run(sd, fl, tmp);                       % MATLAB: t_loss and noise draws come from the seed, as in the S7 flight
    movefile(fullfile(tmp, sprintf('l31b_%s_%d_d%d.mat', fl, sd, sd)), f);
    rmdir(tmp);
end
end
