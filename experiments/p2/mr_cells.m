function [conds, seeds, e_stop, cells, mains, core] = mr_cells()
%MR_CELLS Stage MR (analysis/staged/env/MR_criteria.md): GNSS lost at an unforeseen point, return at once, re-learn
%   in the GNSS zone (a cruise leg of T_cal), re-enter, and how far each flyer then gets. Flyers: E1hd, the four
%   strongest competitors (IAE-R, IAE-R(s), VB, VB(s)) and E0 as PX4's manual sets it up (e0p, the practice
%   baseline); each flies its own flight, closed loop; G3f's cells. Seeds: dev block H 92551-92600 (new; purpose
%   written before use: the mission's development, no decision).
[c3, ~, e_stop, cells, ~, core] = g3f_cells();
mains = struct('name', {'iaer', 'iaert', 'vb', 'vbt', 'e0p', 'e1hd'});
for i = 1:numel(mains)
    mains(i).bank = {mains(i).name};
end
rl = struct('Tmin', 60, 'Tmax', 180, 'lag', 20, 'tol', 0.3, 'man', [0 1], 'cal_man', 0, 'back', 25);
                                    % re-learning leg: [s] CHECK minimum / maximum, [s] CHECK settling lag, [m/s] CHECK
                                    % settling tolerance of the flyer's own wind estimate; manoeuvres 0 nose held /
                                    % 1 nose turned (return only); [m] CHECK: stop before the edge
t = c3(1);
t.relearn = rl;
conds = t([]);
for ic = 1:numel(cells)
    for im = 1:numel(mains)
        c = t;
        c.wind = cells(ic).wind;
        c.speed = cells(ic).speed;
        c.model = cells(ic).model;
        c.main = mains(im).name;
        c.bank = mains(im).bank;
        conds(end + 1) = c; %#ok<AGROW>
    end
end
seeds = 92551:92600;                % CHECK: dev block H (new; user 2026-11-21: the return / re-entry mission)
end
