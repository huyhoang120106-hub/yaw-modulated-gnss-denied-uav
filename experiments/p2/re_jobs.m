function re_jobs(part, nparts)
%RE_JOBS Stage RE development flights (RE_CELLS): worker part of nparts. Files results/env/re_<tag>_cle1he_<seed>.mat.
[conds, seeds, e_stop] = re_cells();
env_run(part, nparts, 're', conds, seeds, {}, e_stop, [], []);
end
