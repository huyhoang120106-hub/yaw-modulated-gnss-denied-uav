function os_jobs(part, nparts)
%OS_JOBS Stage OS (analysis/staged/env/OS_criteria.md): O-init split in two oracles on E2 v2 (e2od: truth drag only;
%   e2ow: truth wind, bias and tilt at the final-pass loss only; bound only) on S3's 150 segments and seeds; worker
%   part of nparts. Files results/env/s3_seg_v5_tdb2a_Y0_cl<e2od|e2ow>_<seed>.mat, read by AP_EXPORT ('lhexport').
[conds, seeds, e_stop] = s3_cells('osplit');
env_run(part, nparts, 's3', conds, seeds, {}, e_stop, [], []);
end
