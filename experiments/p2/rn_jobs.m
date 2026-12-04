function rn_jobs(part, nparts)
%RN_JOBS Stage RN (analysis/staged/env/RN_criteria.md): every flyer re-flown on the fixed base (the drag-measurement
%   noise of PX4, params_default e.acc_model_sigma) on S3's 150 segments and seeds; worker part of nparts. Files
%   results/env/rn_seg_v5_tdb2a_Y0_cl<flyer>_<seed>.mat (a new prefix: the old s3_* files stay as they were).
% revision 8 (4 loops for every flyer): new file prefixes r4* (the rn* files flew the settling rule and are not used)
[conds, seeds, e_stop] = s3_cells('rn');
env_run(part, nparts, 'r4', conds, seeds, {}, e_stop, [], []);
% revision 10: e0p (NM mission and our path) and e0cm with q at PX4's default, files r4q_* / r4qw_*
for set = {'rnq', 'rnqw'}
    [conds, seeds, e_stop] = s3_cells(set{1});
    env_run(part, nparts, strrep(set{1}, 'rn', 'r4'), conds, seeds, {}, e_stop, [], []);
end
% revision 5 (RN_criteria.md): the competitors and E2 v2 with the 60 m figure-eight, files rnw_seg_v5_tdb2a_Y0_cl<flyer>_<seed>.mat
[conds, seeds, e_stop] = s3_cells('rnw');
env_run(part, nparts, 'r4w', conds, seeds, {}, e_stop, [], []);
% revision 7: the noise-adaptive competitors with memory x 0.5 / x 2 on our path, files rnt05_* / rnt2_*
for set = {'rnt05', 'rnt2'}
    [conds, seeds, e_stop] = s3_cells(set{1});
    env_run(part, nparts, strrep(set{1}, 'rn', 'r4'), conds, seeds, {}, e_stop, [], []);
end
end
