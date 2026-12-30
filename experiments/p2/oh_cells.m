function [conds, seeds, e_stop, cells, mains, core] = oh_cells()
%OH_CELLS Stage OH (analysis/staged/env/OH_criteria.md): headroom of E1h, measured with ORACLES (truth given
%   to E1h for the measurement only; never an estimator): e1ho_d the truth drag law, e1ho_dw the truth drag law
%   and the truth wind at the loss (the wind oracle alone is not flown: with a miscalibrated drag the wind
%   estimate compensates it, so resetting the wind alone breaks that balance; OH_criteria.md), e1ho_w the truth wind at
%   the loss (the noise oracle e1ho_n exists but is not flown here: with the simulator's white vibration E1h's
%   own estimate is already exact, so it would show no headroom by construction; RV2.md); against E1h itself. Closed loop, each flies its own
%   flight; G3d's cells, path and branch; seeds: dev block B 92251-92300 (unused by O4; purpose written
%   before use: E1g optimisation, headroom).
[c3, ~, e_stop, cells, ~, core] = g3d_cells();
mains = struct('name', {'e1h', 'e1ho_d'});   % the drag+wind oracle waits for its redesign (OH_criteria.md)
for i = 1:numel(mains)
    mains(i).bank = {mains(i).name};
end
conds = c3([]);
for ic = 1:numel(cells)
    for im = 1:numel(mains)
        c = c3(1);
        c.wind = cells(ic).wind;
        c.speed = cells(ic).speed;
        c.model = cells(ic).model;
        c.main = mains(im).name;
        c.bank = mains(im).bank;
        conds(end + 1) = c; %#ok<AGROW>
    end
end
seeds = 92251:92300;                % CHECK: dev block B (unused by O4, which was withdrawn before its run)
end
