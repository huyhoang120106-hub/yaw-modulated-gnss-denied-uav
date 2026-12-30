function [conds, seeds, e_stop, train_log, win, core, robust] = g1_cells()
%G1_CELLS Stage G1 (analysis/staged/env/G1_criteria.md): the TI-2 flights (E0 flying, GNSS-phase log)
%   with the GNSS velocity logged (cond field gv), on new dev seeds.
%     core    turbulent winds dry02, dry05, dry10, vk05, light (MoTUS), moderate, strong (WFIP2)
%             x path speed 3, 5, 8 m/s x model 'base', 'vp015', 'vp085' (no vibration; post-filter
%             motor vibration of real PX4 logs, B2a: 0.15 / 0.85 m/s^2)
%     robust  speed 5 m/s, the same winds, model 'vp280' (the outlying B2a vehicle, 2.8 m/s^2) and
%             'sh08' (truth drag law with a linear share, not the filter's quadratic law)
%   The wind direction is uniform per seed (as ENV).
[c2, ~, e_stop, train_log, win] = ti2_cells();
t = c2(1);
t.gv = true;
winds = {'dry02', 'dry05', 'dry10', 'vk05', 'light', 'moderate', 'strong'};   % CHECK: turbulent winds (user scope, decisions.md 2026-11-13)
speeds = [3 5 8];                   % [m/s] CHECK: path speeds (as TI-2)
conds = t([]);
for m = {'base', 'vp015', 'vp085'}
    for iw = 1:numel(winds)
        for v = speeds
            c = t;
            c.wind = winds{iw};
            c.speed = v;
            c.model = m{1};
            conds(end + 1) = c; %#ok<AGROW>
        end
    end
end
core = 1:numel(conds);
for m = {'vp280', 'sh08'}
    for iw = 1:numel(winds)
        c = t;
        c.wind = winds{iw};
        c.speed = 5;
        c.model = m{1};
        conds(end + 1) = c; %#ok<AGROW>
    end
end
robust = numel(core) + 1:numel(conds);
seeds = 92117:92124;                % CHECK: new dev seeds (TI-2 / TI-2V used 92109-92116, where G1 was designed)
end
