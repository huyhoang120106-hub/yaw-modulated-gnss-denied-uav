function b3e_jobs(part, nparts)
%B3E_JOBS Stage B3e flights (analysis/staged/B3e_criteria.md): measured WFIP2 3D turbulence,
%   paired E0-3D / Lg-3D, T_med truth, worker part of nparts.
J = {'r1', 'moderate_r', 92101:92130; 'r0', 'light_r', 92101:92125; 'r2', 'strong_r', 92101:92180};
for j = 1:size(J, 1)
    for m = {'e0', 'lg'}
        p3_run(part, nparts, ['b3e_' J{j, 1} '_' m{1}], J{j, 2}, J{j, 3}, struct('mode', m{1}, 'truth', 'med'));
    end
end
end
