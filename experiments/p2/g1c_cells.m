function [conds, seeds, e_stop, train_log, win, core, robust] = g1c_cells()
%G1C_CELLS Stage G1c (analysis/staged/env/G1c_criteria.md): the gust measurement of E1g with the lag-1
%   statistic, E1g FLYING the vehicle (closed loop on its own estimate; E0 passive), at the real vibration
%   levels (RV1-RV1c, user 2026-11-14), GNSS velocity logged.
%     core    turbulent winds x path speed 3, 5, 8 m/s x vibration vp015, vp085, vp220 (0.15 / 0.85 / 2.2)
%     robust  5 m/s, the same winds, vibration vp085, x drag sh08 (truth law with a linear share), dp15,
%             dm15 (calibration off by +15 / -15 %)
[cg, ~, e_stop, train_log, win] = g1_cells();
t = cg(1);
t.bank = {'e1g'};                   % CHECK: E1g flies (main 'e1g'); E0 passive
t.main = 'e1g';
t.e1est = 'lag1';                   % CHECK: the statistic under test
winds = {'dry02', 'dry05', 'dry10', 'vk05', 'light', 'moderate', 'strong'};   % CHECK: as G1
conds = t([]);
for m = {'vp015', 'vp085', 'vp220'}
    for iw = 1:numel(winds)
        for v = [3 5 8]             % [m/s] CHECK: as G1
            c = t;
            c.wind = winds{iw};
            c.speed = v;
            c.model = m{1};
            conds(end + 1) = c; %#ok<AGROW>
        end
    end
end
core = 1:numel(conds);
for m = {'sh08', 'dp15', 'dm15'}
    for iw = 1:numel(winds)
        c = t;
        c.wind = winds{iw};
        c.speed = 5;
        c.model = [m{1} '+vp085'];
        conds(end + 1) = c; %#ok<AGROW>
    end
end
robust = numel(core) + 1:numel(conds);
seeds = 92191:92198;                % CHECK: dev seeds never flown, 8 per cell (as G1 / E1a)
end
