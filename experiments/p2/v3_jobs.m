function v3_jobs(part, nparts)
%V3_JOBS Stage V3 (analysis/staged/env/V3_criteria.md): E2 v3 (bank member e2s, E2 v2 + loss smoothing) on S3's 150
%   segments and seeds; worker part of nparts. Files results/env/s3_seg_v5_tdb2a_Y0_cle2s_<seed>.mat, read by
%   V3_SUMMARY with S3's and S3b's files.
[conds, seeds, e_stop] = s3_cells('e2s');
env_run(part, nparts, 's3', conds, seeds, {}, e_stop, [], []);
end
