function dm_jobs(part, nparts)
%DM_JOBS Stage DM (analysis/staged/env/DM_criteria.md): E2 v2 with the mixed-form drag calibration (bank member e2m)
%   on S3's 150 segments and seeds; worker part of nparts. Files results/env/s3_seg_v5_tdb2a_Y0_cle2m_<seed>.mat.
[conds, seeds, e_stop] = s3_cells('e2m');
env_run(part, nparts, 's3', conds, seeds, {}, e_stop, [], []);
end
