function s3b_jobs(part, nparts)
%S3B_JOBS Stage S3b (analysis/staged/env/S3b_criteria.md): E2 v2 (bank member e2o, its wind law from the observed
%   wind) on S3's 150 segments and seeds; worker part of nparts. Files results/env/s3_seg_v5_tdb2a_Y0_cle2o_<seed>.mat,
%   read by S3B_SUMMARY together with S3's files of the other flyers.
[conds, seeds, e_stop] = s3_cells('e2o');
env_run(part, nparts, 's3', conds, seeds, {}, e_stop, [], []);
end
