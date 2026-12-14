function [conds, seeds, e_stop, cells, mains, core, reuse] = g3e_cells()
%G3E_CELLS Stage G3e (analysis/staged/env/G3e_criteria.md): G3d's flights (same cells, seeds, path,
%   branch) with the competitor set of 2026-11-15 (user): kdall (fixed-wing VDM) replaced by the quadrotor
%   VDM of Crocoll (dissertation KIT 2015), and the two published noise-adaptive Kalman filters added
%   (IAE, Mohamed & Schwarz 1999; VB-AKF, Sarkka & Nummenmaa 2009), each in both readings of its
%   epoch-based settings (AKF_PARAMS). E1g, E0, A2 and E0+noise are not re-flown: their G3d files
%   (same seed, wind, vibration, truth drag law and path; code paths unchanged, G3e_criteria.md) are
%   read (reuse = the mains read from set 'g3d').
%     conds  only the new flyers (set 'g3e')
%     mains  every flyer of the summary, in its order; reuse(i) = true: read from the G3d files
[c3, seeds, e_stop, cells, ~, core] = g3d_cells();
mains = struct('name', {'e0p', 'linc', 'crc', 'iaer', 'iaert', 'iaeq', 'iaeqt', 'vb', 'vbt', 'e1g', 'e0c'});
for i = 1:numel(mains)
    mains(i).bank = {mains(i).name};
end
reuse = ismember({mains.name}, {'e0p', 'linc', 'e1g', 'e0c'});
conds = c3([]);
for ic = 1:numel(cells)
    for im = find(~reuse)
        c = c3(1);
        c.wind = cells(ic).wind;
        c.speed = cells(ic).speed;
        c.model = cells(ic).model;
        c.main = mains(im).name;
        c.bank = mains(im).bank;
        conds(end + 1) = c; %#ok<AGROW>
    end
end
end
