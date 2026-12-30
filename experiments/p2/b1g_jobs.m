function b1g_jobs(part, nparts)
%B1G_JOBS Stage B1g part 2 runs (analysis/staged/B1g_criteria.md) for worker part of nparts.
e0 = struct('shadow_only', true, 'return_mode', 'none', 'oracles', false, 'T_cal', 40);
l0 = e0;
l0.shadow = true;
l0.shadow_control = true;
l0.e0_drag = true;
lg = l0;
lg.mixed_filter = true;
s50 = 92151:92200;
s25 = 92151:92175;
% truth: tag, share ([] = CB quadratic), variant
Tr = {'med', [0.80; 0.75], ''; 'lo', [0.68; 0.55], ''; 'hi', [0.98; 0.93], ''; 'Q', [], ''; 'L', [], 'lin_drag'};
J = {};
for c = {'light', 'moderate'}
    for f = {'e0', e0; 'lg', lg; 'l0', l0}.'
        J(end + 1, :) = {1, c{1}, s50, f{1}, f{2}}; %#ok<AGROW>
    end
end
for it = 2:5
    for f = {'e0', e0; 'lg', lg}.'
        J(end + 1, :) = {it, 'moderate', s25, f{1}, f{2}}; %#ok<AGROW>
        if it == 5
            J(end + 1, :) = {it, 'light', s25, f{1}, f{2}}; %#ok<AGROW>
        end
    end
end
for j = 1:size(J, 1)
    t = Tr(J{j, 1}, :);
    cfg = J{j, 5};
    if ~isempty(t{2})
        cfg.truth_share = t{2};
    end
    if ~isempty(t{3})
        cfg.variant = t{3};
    end
    p2_run(part, nparts, ['g_' t{1} '_' J{j, 4}], J{j, 2}, J{j, 3}, cfg);
end
end
