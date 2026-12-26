function [conds, seeds, e_stop, train_log, win, core, robust] = dr_cells()
%DR_CELLS Stage DR (analysis/staged/env/DR_criteria.md): realistic drag. The truth drag law is drawn per
%   seed (model 'tdb2a': linear share at 10 m/s per axis in B2a's measured range); E1g calibrates its drag
%   by E1G_DRAGFIT on the figure-eight before the gust window (cond field e1cal) and flies the vehicle
%   (as G1c, lag-1 statistic); vibration at the real levels.
%     core    turbulent winds x path speed 3, 5, 8 m/s x vibration vp015, vp085, vp220
[c1, ~, e_stop, train_log, win] = g1c_cells();
t = c1(1);
t.e1cal = true;                     % CHECK: the calibration under test
winds = {'dry02', 'dry05', 'dry10', 'vk05', 'light', 'moderate', 'strong'};   % CHECK: as G1 / G1c
conds = t([]);
for m = {'vp015', 'vp085', 'vp220'}
    for iw = 1:numel(winds)
        for v = [3 5 8]             % [m/s] CHECK: as G1c
            c = t;
            c.wind = winds{iw};
            c.speed = v;
            c.model = ['tdb2a+' m{1}];
            conds(end + 1) = c; %#ok<AGROW>
        end
    end
end
core = 1:numel(conds);
robust = zeros(1, 0);
seeds = [92184:92190, 92199];       % CHECK: the last dev seeds never flown, 8 per cell
end
