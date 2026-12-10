function [conds, seeds, e_stop, cells, train, test] = rt_cells()
%RT_CELLS Stage RT (analysis/staged/env/RT_criteria.md): the return rule, 2D development. E1h flies (closed loop)
%   the 6 core cells (light, moderate x real-vibration groups low / mid / high; G3d's path and branch), the
%   straight branch as before plus out-and-back trials (turn at the grid times after the loss, per W, stopped
%   at the first failure). Seeds: CS2's data, training 92301-92400 (V3, OHR blocks C, D), test 92401-92470
%   (G3f, SC blocks E, F).
[c3, ~, e_stop] = g3f_cells();
c3 = c3(strcmp({c3.main}, 'e1h'));
cells = struct('wind', {c3.wind}, 'speed', {c3.speed}, 'model', {c3.model});
ret = struct('grid', [0 2 4 5 6 8 10 12 15 18 22 26 30 35 40 50 60 70 80 100 120 140], ...   % [s] CHECK: turn times (0: at once)
    'W', [20 50], 'slack', 60);     % [m] CHECK: corridor widths (as G3d); [s] CHECK: trial horizon slack
conds = c3;
for i = 1:numel(conds)
    conds(i).ret = ret;
end
train = 92301:92400;                % CHECK: CS2's training seeds (dev blocks C, D)
test = 92401:92470;                 % CHECK: CS2's test seeds (dev blocks E, F 92451-92470)
seeds = [train, test];
end
