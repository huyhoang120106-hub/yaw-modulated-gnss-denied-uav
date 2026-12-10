function rns_jobs(part, nparts)
%RNS_JOBS Stage RN sweep (analysis/staged/env/RN_criteria.md): the base filter's drag-measurement model error swept,
%   RNS_VALUES (the main value, PX4's, is flown by RN_JOBS), for ours (e2c, its own claimed drag uncertainty) and the strongest competitor (vbt); and the
%   claimed drag uncertainty 2 / 4 % (e2cf, e2k4) on the main base. S3's 150 segments and seeds; worker part of
%   nparts. Files results/env/rn<100 x value>_seg_v5_tdb2a_Y0_cl<flyer>_<seed>.mat and rn_seg_..._cl<e2cf|e2k4>_*.mat.
[conds, seeds, e_stop] = s3_cells('rns');
for v = rns_values()
    cv = conds;
    for i = 1:numel(cv)
        cv(i).ram_sd = v;
    end
    env_run(part, nparts, sprintf('r4%03d', round(100*v)), cv, seeds, {}, e_stop, [], []);   % RN revision 8: r4 prefix
end
[conds, seeds, e_stop] = s3_cells('rnc');
env_run(part, nparts, 'r4', conds, seeds, {}, e_stop, [], []);
end
