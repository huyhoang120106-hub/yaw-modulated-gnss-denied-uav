function b1diag_jobs(part, nparts)
%B1DIAG_JOBS Stage B1-diag runs (analysis/staged/B1_diag_criteria.md) for worker part of nparts.
lin = struct('shadow_only', true, 'return_mode', 'none', 'oracles', false, 'T_cal', 40, ...
    'shadow', true, 'shadow_control', true, 'e0_drag', true);
nl = lin;
nl.relin = 'nl';
ls = lin;
ls.relin = 'loss';
lw = lin;
lw.law_linear = true;
s = 92101:92125;
J = {'bd_nl_a', 'light', nl, ''; 'bd_nl_a', 'moderate', nl, ''; 'bd_nl_b', 'light', nl, 'lin_drag'; ...
    'bd_nl_e', 'moderate', nl, 'Dp'; 'bd_loss_a', 'light', ls, ''; 'bd_law_b', 'light', lw, 'lin_drag'};
for j = 1:size(J, 1)
    cfg = J{j, 3};
    if ~isempty(J{j, 4})
        cfg.variant = J{j, 4};
    end
    p2_run(part, nparts, J{j, 1}, J{j, 2}, s, cfg);
end
end
