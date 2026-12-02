function rn_jobs(part, nparts)
%RN_JOBS Stage RN (analysis/staged/env/RN_criteria.md): every flyer re-flown on the fixed base (the drag-measurement
%   noise of PX4, params_default e.acc_model_sigma) on S3's 150 segments and seeds; worker part of nparts. Files
%   results/env/rn_seg_v5_tdb2a_Y0_cl<flyer>_<seed>.mat (a new prefix: the old s3_* files stay as they were).
[conds, seeds, e_stop] = s3_cells('rn');
env_run(part, nparts, 'rn', conds, seeds, {}, e_stop, [], []);
end
