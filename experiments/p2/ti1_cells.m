function [conds, seeds, e_stop, train_log, win] = ti1_cells()
%TI1_CELLS Stage TI-1 (analysis/staged/env/TI1_criteria.md): can the turbulence intensity be measured
%   from the GNSS-phase accelerometer without the drag scale? E0 flying (closed loop, as ENV-G), the
%   ENV-G winds, GNSS-phase log (ENV_TRAIN_SAMPLE rows 1:17) every train_log s; a 1 s branch after
%   the loss (only the GNSS phase is read).
[cg, seeds, e_stop] = envg_cells();
conds = cg(strcmp({cg.main}, 'std'));
for i = 1:numel(conds)
    conds(i).horizon = 1;           % [s] NUMERIC: the branch is not read
end
train_log = 0.02;                   % [s] NUMERIC: log period (every 4th filter step, 50 Hz)
win = [10 Inf];                     % [s] CHECK: window from the end of the speed-up + 10 s to t_loss
end
