function [conds, seeds, e_stop, cells, mains, core] = yr_cells()
%YR_CELLS Stage YR (analysis/staged/env/YR_criteria.md): how far can each flyer go after an unforeseen GNSS loss and
%   still come back, and is turning the nose (yaw 180 deg) on the return workable? E1hd and the four strongest
%   competitors (IAE-R, IAE-R(s), VB, VB(s)) each fly G3f's cells, closed loop, with out-and-back trials from the
%   loss: the turn at the grid times, per W, for two manoeuvres (0: nose held, flown backwards; 1: nose turned by
%   180 deg), stopped at the first failure. Seeds: dev block H 92551-92600 (new; purpose written before use:
%   the return manoeuvre and the return capability; development, no decision).
[c3, ~, e_stop, cells, ~, core] = g3f_cells();
mains = struct('name', {'iaer', 'iaert', 'vb', 'vbt', 'e1hd'});
for i = 1:numel(mains)
    mains(i).bank = {mains(i).name};
end
ret = struct('grid', [0 2 4 5 6 8 10 12 15 18 22 26 30 35 40 50 60 70 80 100 120 140], ...   % [s] CHECK: as RT
    'W', [20 50], 'slack', 60, 'yaw', [0 1]);   % [m] CHECK: as G3d; [s] CHECK: as RT; manoeuvres 0 / 1
t = c3(1);
conds = c3([]);
for ic = 1:numel(cells)
    for im = 1:numel(mains)
        c = t;
        c.wind = cells(ic).wind;
        c.speed = cells(ic).speed;
        c.model = cells(ic).model;
        c.main = mains(im).name;
        c.bank = mains(im).bank;
        c.ret = ret;
        conds(end + 1) = c; %#ok<AGROW>
    end
end
seeds = 92551:92600;                % CHECK: dev block H (new; user 2026-11-21: the return manoeuvre and capability)
end
