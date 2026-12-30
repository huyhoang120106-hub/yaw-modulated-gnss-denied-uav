function yd_jobs(part, nparts)
%YD_JOBS Stage YD (analysis/staged/env/YD_criteria.md; diagnosis): e2cf (E2 YC with the floor drag uncertainty) and
%   e2oy (E2 v2 on the YC mission) on S3's 150 segments and seeds; worker part of nparts. Files
%   results/env/s3_seg_v5_tdb2a_Y0_cl<e2cf|e2oy>_<seed>.mat.
[conds, seeds, e_stop] = s3_cells('ycd');
env_run(part, nparts, 's3', conds, seeds, {}, e_stop, [], []);
end
