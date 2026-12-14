function yc_jobs(part, nparts)
%YC_JOBS Stage YC phase 1 (analysis/staged/env/YC_criteria.md): E2 YC (bank member e2c: whole-series drag calibration)
%   on the YC calibration figure-eight (half width 20 m, heading changes, all loops), S3's 150 segments and seeds;
%   worker part of nparts. Files results/env/s3_seg_v5_tdb2a_Y0_cle2c_<seed>.mat.
[conds, seeds, e_stop] = s3_cells('e2c');
env_run(part, nparts, 's3', conds, seeds, {}, e_stop, [], []);
end
