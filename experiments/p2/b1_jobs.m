function b1_jobs(part, nparts)
%B1_JOBS Stage B1 runs (analysis/staged/B1_criteria.md) for worker part of nparts.
base = struct('shadow_only', true, 'return_mode', 'none', 'oracles', false, 'T_cal', 40);
lin = base;
lin.shadow = true;
lin.shadow_control = true;
lin.e0_drag = true;
s50 = 92101:92150;
s25 = 92101:92125;
J = {'b1a_lin', 'light', s50, lin, ''; 'b1a_lin', 'moderate', s50, lin, ''};
for v = {'lin_drag', 'b1b'; 'head_3', 'b1c'; 'Dm', 'b1d'; 'Dp', 'b1e'}.'
    cls = {'moderate'};
    if strcmp(v{2}, 'b1b')
        cls = {'light', 'moderate'};
    end
    for c = cls
        J(end + 1, :) = {[v{2} '_e0'], c{1}, s25, base, v{1}}; %#ok<AGROW>
        J(end + 1, :) = {[v{2} '_lin'], c{1}, s25, lin, v{1}}; %#ok<AGROW>
    end
end
for j = 1:size(J, 1)
    cfg = J{j, 4};
    if ~isempty(J{j, 5})
        cfg.variant = J{j, 5};
    end
    p2_run(part, nparts, J{j, 1}, J{j, 2}, J{j, 3}, cfg);
end
end
