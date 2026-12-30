function s3d_jobs(part, nparts)
%S3D_JOBS PLAN_v5 S3, the added comparison flyer e2d (E2 + E1hd's drift correction; S3_CELLS('extra')): worker part
%   of nparts. Files results/env/s3_seg_v5_tdb2a_Y0_cle2d_<seed>.mat (read by S3_SUMMARY when present).
[conds, seeds, e_stop] = s3_cells('extra');
env_run(part, nparts, 's3', conds, seeds, {}, e_stop, [], []);
end
