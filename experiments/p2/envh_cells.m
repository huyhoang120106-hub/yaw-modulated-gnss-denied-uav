function [conds, seeds, e_stop, tq] = envh_cells()
%ENVH_CELLS Stage ENV-H diagnosis (analysis/staged/env/ENVH_criteria.md): the ENV-G flights of E0 and kdall
%   flown again (same seeds, winds, path, closed loop) with the error-split log (o.env.sw).
[cg, seeds, e_stop] = envg_cells();
conds = cg(ismember({cg.main}, {'std', 'kdall'}));
tq = [60 120 300];                  % [s] CHECK: fixed times after the loss (300 = branch end)
end
