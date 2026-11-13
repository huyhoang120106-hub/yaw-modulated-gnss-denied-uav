function [conds, seeds, e_stop, train_log, win, core, robust] = ti2v_cells()
%TI2V_CELLS Stage TI-2V (analysis/staged/env/TI2V_criteria.md): TI-2's vibration cells flown with the
%   vibration actually on (TI-2's 'vib1' used WPN_PARAMS n.vib entry 1 = off). Speed 5 m/s, the
%   turbulent winds of TI-2, the TI-2 seeds, so each flight pairs with TI-2's 'base' flight.
%     core    model 'vib1' (15 m/s^2 raw per-sample std at hover: the normal upper bound)
%     robust  model 'vib2' (30 m/s^2: the limit of normally acceptable vibration, peaks)
[c2, seeds, e_stop, train_log, win] = ti2_cells();
t = c2(1);
turb = {'dry05', 'dry10', 'vk05', 'light', 'moderate', 'strong'};
conds = t([]);
for m = {'vib1', 'vib2'}
    for iw = 1:numel(turb)
        c = t;
        c.wind = turb{iw};
        c.speed = 5;
        c.model = m{1};
        conds(end + 1) = c; %#ok<AGROW>
    end
end
core = 1:numel(turb);
robust = numel(turb) + 1:numel(conds);
end
