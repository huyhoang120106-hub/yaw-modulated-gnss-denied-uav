function [conds, seeds, e_stop, cells, mains, core] = m8_cells()
%M8_CELLS Stage M8 (analysis/staged/env/M8_criteria.md): as MR (GNSS lost at an unforeseen point, return at once,
%   nose held), then from the same regain state two re-learning legs, each followed by the re-entry and the second
%   pass: 'cruise' (MR's leg, reproduced) and 'f8' (loops of the pre-loss figure-eight on the stop point, heading
%   held). Flyers and cells as MR. Seeds: dev block H 92551-92600, as MR (development of the same mission; the
%   cruise leg must reproduce MR's files).
[c3, ~, e_stop, cells, ~, core] = g3f_cells();
mains = struct('name', {'iaer', 'iaert', 'vb', 'vbt', 'e0p', 'e1hd'});
for i = 1:numel(mains)
    mains(i).bank = {mains(i).name};
end
rl = struct('Tmin', 60, 'Tmax', 180, 'lag', 20, 'tol', 0.3, 'man', 0, 'cal_man', 0, 'back', 25, ...
    'legs', {{'cruise', 'f8'}});
                                    % as MR ([s] CHECK minimum / maximum, [s] CHECK settling lag, [m/s] CHECK settling
                                    % tolerance, [m] CHECK stop before the edge); return nose held only (MR: held is as
                                    % safe or safer); legs: MR's cruise leg and the figure-eight, from the same regain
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
seeds = 92551:92600;                % CHECK: dev block H, as MR (in-flight pairing of the two legs; MR reproduced)
end
