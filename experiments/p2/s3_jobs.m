function s3_jobs(part, nparts)
%S3_JOBS PLAN_v5 S3 flights (S3_CELLS): worker part of nparts. Files results/env/s3_seg_v5_tdb2a_Y0_cl<flyer>_<seed>.mat.
[conds, seeds, e_stop] = s3_cells();
env_run(part, nparts, 's3', conds, seeds, {}, e_stop, [], []);
end
