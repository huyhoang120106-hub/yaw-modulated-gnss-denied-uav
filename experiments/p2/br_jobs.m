function br_jobs(part, nparts)
%BR_JOBS Stage BR (analysis/staged/env/BR_criteria.md): E2 YC with the accelerometer bias re-initialised from the
%   calibration's own offset, claimed drag uncertainty 1 / 2 / 8 % (e2b1, e2b2, e2b8), on S3's 150 segments and seeds,
%   the YC mission; worker part of nparts. Files results/env/s3_seg_v5_tdb2a_Y0_cl<e2b1|e2b2|e2b8>_<seed>.mat.
[conds, seeds, e_stop] = s3_cells('br');
env_run(part, nparts, 's3', conds, seeds, {}, e_stop, [], []);
end
