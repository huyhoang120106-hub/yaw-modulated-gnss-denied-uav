function [conds, seeds, e_stop, train_log, win, core, robust] = ti2_cells()
%TI2_CELLS Stage TI-2 (analysis/staged/env/TI2_criteria.md): the TI-1 flights (E0 flying, GNSS-phase
%   log every train_log s, 1 s branch) over every case at once, on new dev seeds, with the truth wind
%   in the log (ENV_TRAIN_SAMPLE rows 18:19).
%     core    winds calm, steady2, steady5, dry02, dry05, dry10, vk05, light (MoTUS), moderate, strong
%             (WFIP2) x path speed 3, 5, 8 m/s, model 'base'
%     robust  speed 5 m/s, the turbulent winds dry05, dry10, vk05, light, moderate, strong, with
%             model 'sh08' (truth drag law with a linear share, not the filter's quadratic law) and
%             'vib1' (motor vibration, WPN_PARAMS n.vib level 1)
%   The wind direction is uniform per seed (as ENV).
[c1, ~, e_stop, train_log, win] = ti1_cells();
t = c1(1);
winds = {'calm', 'steady2', 'steady5', 'dry02', 'dry05', 'dry10', 'vk05', 'light', 'moderate', 'strong'};
speeds = [3 5 8];                   % [m/s] CHECK: path speeds (ENV 5 m/s; slow and fast cruise)
turb = {'dry05', 'dry10', 'vk05', 'light', 'moderate', 'strong'};
conds = t([]);
for iw = 1:numel(winds)
    for v = speeds
        c = t;
        c.wind = winds{iw};
        c.speed = v;
        c.model = 'base';
        conds(end + 1) = c; %#ok<AGROW>
    end
end
core = 1:numel(conds);
for m = {'sh08', 'vib1'}
    for iw = 1:numel(turb)
        c = t;
        c.wind = turb{iw};
        c.speed = 5;
        c.model = m{1};
        conds(end + 1) = c; %#ok<AGROW>
    end
end
robust = numel(core) + 1:numel(conds);
seeds = 92109:92116;                % new dev seeds: the TI-2 statistic was designed after seeing TI-1
end
