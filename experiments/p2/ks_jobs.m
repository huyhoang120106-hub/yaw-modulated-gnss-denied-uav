function ks_jobs(part, nparts)
%KS_JOBS Stage KS (analysis/staged/env/KS_criteria.md): E2 YC with the calibrated drag's claimed relative uncertainty
%   set to 1, 4, 8 % (e2k1, e2k4, e2k8) on S3's 150 segments and seeds, the YC mission; worker part of nparts. Files
%   results/env/s3_seg_v5_tdb2a_Y0_cl<e2k1|e2k4|e2k8>_<seed>.mat. 2 % (e2cf) and the calibration's own (e2c) exist.
[conds, seeds, e_stop] = s3_cells('ks');
env_run(part, nparts, 's3', conds, seeds, {}, e_stop, [], []);
end
