function ob_jobs(part, nparts)
%OB_JOBS Stage OB (analysis/staged/env/OB_criteria.md): the two oracles on E2 v2 (O-init e2oi, O-full e2of; bound
%   only, never an estimator) on S3's 150 segments and seeds; worker part of nparts. Files
%   results/env/s3_seg_v5_tdb2a_Y0_cl<e2oi|e2of>_<seed>.mat, read by OB_SUMMARY with S3's and S3b's files.
[conds, seeds, e_stop] = s3_cells('oracle');
env_run(part, nparts, 's3', conds, seeds, {}, e_stop, [], []);
end
