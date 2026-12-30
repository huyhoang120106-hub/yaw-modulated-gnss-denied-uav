function b1h_jobs(part, nparts)
%B1H_JOBS Stage B1h (analysis/staged/B1h_criteria.md): strong-wind flights (E0, Lg; T_med;
%   seeds 92101-92200), then the per-seed bounds (B1H_BOUNDS) for worker part of nparts.
e0 = struct('shadow_only', true, 'return_mode', 'none', 'oracles', false, 'T_cal', 40, ...
    'truth_share', [0.80; 0.75]);
lg = e0;
lg.shadow = true;
lg.shadow_control = true;
lg.e0_drag = true;
lg.mixed_filter = true;
p2_run(part, nparts, 'g_med_e0', 'strong', 92101:92200, e0);
p2_run(part, nparts, 'g_med_lg', 'strong', 92101:92200, lg);
b1h_bounds(part, nparts);
end
