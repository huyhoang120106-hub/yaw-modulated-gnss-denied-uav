function v4_jobs(part, nparts)
%V4_JOBS Stage V4 (analysis/staged/env/V4_criteria.md): E2 v4 (bank member e2r, E2 v3 + re-observation) on S3's 150
%   segments and seeds; worker part of nparts. Files results/env/s3_seg_v5_tdb2a_Y0_cle2r_<seed>.mat, read by
%   V3_SUMMARY(od, 'e2r') with S3's and S3b's files.
[conds, seeds, e_stop] = s3_cells('e2r');
env_run(part, nparts, 's3', conds, seeds, {}, e_stop, [], []);
end
