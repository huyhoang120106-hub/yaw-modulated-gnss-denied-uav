function f = spd_flyers()
%SPD_FLYERS The 33 flyers of the dev run 'spd' (analysis/staged/env/SPEED_criteria.md Section 2): eight flyers of S8, each with its final pass at 5, 8, 11
%   and 14 m/s, and E2 at the speed it chooses itself (the on-board check of the offline selection).
b = {'e2cm5', 'e0cm5_pool', 'iaer1005', 'iaer1005_q10', 'vb5', 'vb5_q05', 'e0p_def_cm', 'e0p_def_hd'};
v = {'v05', 'v08', 'v11', 'v14'};
f = cell(1, 0);
for i = 1:numel(b)
    for j = 1:numel(v)
        f{end + 1} = [b{i} '_' v{j}]; %#ok<AGROW>
    end
end
f{end + 1} = 'e2cm5_va';
end
