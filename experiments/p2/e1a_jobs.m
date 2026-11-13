function e1a_jobs(part, nparts)
%E1A_JOBS Stage E1a flights (E1A_CELLS): worker part of nparts. Files results/env/e1a_<tag>_<seed>.mat.
[cs, ss, ck, sk, e_stop, train_log] = e1a_cells();
env_run(part, nparts, 'e1a', ck, sk, {'e1g'}, e_stop, train_log, []);
env_run(part, nparts, 'e1a', cs, ss, {'e1g'}, e_stop, train_log, []);
end
