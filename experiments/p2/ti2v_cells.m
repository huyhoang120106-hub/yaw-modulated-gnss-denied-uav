function [conds, seeds, e_stop, train_log, win, core, robust] = ti2v_cells()
%TI2V_CELLS Stage TI-2V (analysis/staged/env/TI2V_criteria.md): motor vibration actually on (TI-2's
%   'vib1' used WPN_PARAMS n.vib entry 1 = off), at the post-filter level of real PX4 logs (B2a; the
%   raw 15 m/s^2 level made E0 diverge 7.5 s after take-off in a smoke flight). Speed 5 m/s, the
%   turbulent winds of TI-2, the TI-2 seeds, so each flight pairs with TI-2's 'base' flight.
%     core    models 'vp015', 'vp085' (B2a residual RMSE range 0.15-0.85 m/s^2)
%     robust  model 'vp280' (2.8 m/s^2: the one outlying B2a vehicle)
[c2, seeds, e_stop, train_log, win] = ti2_cells();
t = c2(1);
turb = {'dry05', 'dry10', 'vk05', 'light', 'moderate', 'strong'};
conds = t([]);
for m = {'vp015', 'vp085', 'vp280'}
    for iw = 1:numel(turb)
        c = t;
        c.wind = turb{iw};
        c.speed = 5;
        c.model = m{1};
        conds(end + 1) = c; %#ok<AGROW>
    end
end
core = 1:2*numel(turb);
robust = 2*numel(turb) + 1:numel(conds);
end
