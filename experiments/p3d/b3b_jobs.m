function b3b_jobs(part, nparts)
%B3B_JOBS Stage B3b flights (analysis/staged/B3b_criteria.md): E0-3D in the loop, T_med truth,
%   seeds 92101-92125, light and moderate, worker part of nparts.
for c = {'moderate', 'light'}
    p3_run(part, nparts, 'b3_e0', c{1}, 92101:92125, struct('mode', 'e0', 'truth', 'med'));
end
end
