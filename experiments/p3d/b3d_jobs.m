function b3d_jobs(part, nparts)
%B3D_JOBS Stage B3d flights (analysis/staged/B3d_criteria.md) for worker part of nparts:
%   paired E0-3D / Lg-3D flights per cell (C1 nominal light + moderate, C2 vertical gust x 2,
%   C3a T_L, C3b T_Q, C4 strong).
s25 = 92151:92175;
J = {'c1', 'moderate', s25, struct('truth', 'med'); 'c1', 'light', s25, struct('truth', 'med'); ...
    'c2', 'moderate', s25, struct('truth', 'med', 'sw_mult', 2); 'c3a', 'moderate', s25, struct('truth', 'L'); ...
    'c3b', 'moderate', s25, struct('truth', 'Q'); 'c4', 'strong', 92101:92160, struct('truth', 'med')};
for j = 1:size(J, 1)
    for m = {'e0', 'lg'}
        cfg = J{j, 4};
        cfg.mode = m{1};
        p3_run(part, nparts, ['b3d_' J{j, 1} '_' m{1}], J{j, 2}, J{j, 3}, cfg);
    end
end
end
