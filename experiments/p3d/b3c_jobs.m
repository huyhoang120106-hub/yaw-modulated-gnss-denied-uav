function b3c_jobs(part, nparts, seeds)
%B3C_JOBS Stage B3c smoke (analysis/staged/B3c_criteria.md): Lg-3D in the loop, moderate, T_med.
if nargin < 3
    seeds = 92196:92200;
end
p3_run(part, nparts, 'b3_lg_smoke', 'moderate', seeds, struct('mode', 'lg', 'truth', 'med'));
end
