function [conds, seeds, e_stop, cells, mains] = rc_cells()
%RC_CELLS Stage RC (analysis/staged/env/RC_criteria.md; room check): E1h with its process noise on the mean wind
%   and / or the velocity scaled (members e1hqw3, e1hqw10, e1hqv3, e1hqv10, e1hqwv3), the NM mission (NM_CELLS(1)
%   settings) on the NM cells and seeds (dev block I, 92601-92650), paired with NM step 1's E1h. Files share NM's
%   set name ('nm'): results/env/nm_<tag>_Y0_cl<member>_<seed>.mat.
[c1, seeds, e_stop, cells] = nm_cells(1);
nm = {'e1hqw3', 'e1hqw10', 'e1hqv3', 'e1hqv10', 'e1hqwv3'};
mains = struct('name', nm);
t = c1(1);
conds = t([]);
for ic = 1:numel(cells)
    for im = 1:numel(nm)
        c = t;
        c.wind = cells(ic).wind;
        c.speed = cells(ic).speed;
        c.model = cells(ic).model;
        c.main = nm{im};
        c.bank = nm(im);
        conds(end + 1) = c; %#ok<AGROW>
    end
end
end
