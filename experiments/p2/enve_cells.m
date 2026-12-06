function [conds, seeds, e_stop] = enve_cells()
%ENVE_CELLS Stage ENV-E pilot (analysis/staged/env/ENVE_criteria.md): the candidate 'kdhold' (drag scale
%   estimated while GNSS is available, held from loss detection on) in closed loop, against kdall and E0.
%   Cells: light and moderate wind and von Karman 0.5 m/s at 5 m/s, calm at 10 m/s; 300 s branch.
%   Flights: kdall flying (passive kdhold, E0), kdhold flying (passive E0); E0 flying (passive kdall,
%   kdhold) only in calm and vk05 - in light and moderate wind the E0-flown flights of the ENV-D pilot
%   (same seeds, platform and branch length) are the reference.
conds = struct('wind', {}, 'speed', {}, 'model', {}, 'yaw', {}, 'horizon', {}, 'ctrl', {}, 'main', {}, 'bank', {});
H = 300;                            % [s] CHECK: pilot branch length (as ENV-D)
cl = struct('wind', {'light', 'moderate', 'calm', 'vk05'}, 'speed', {5, 5, 10, 5});
for i = 1:numel(cl)
    b = struct('wind', cl(i).wind, 'speed', cl(i).speed, 'model', 'base', 'yaw', 'Y0', 'horizon', H, 'ctrl', 'est');
    b.main = 'kdall'; b.bank = {'kdhold', 'stdp'};
    conds(end + 1) = b; %#ok<AGROW>
    b.main = 'kdhold'; b.bank = {'stdp'};
    conds(end + 1) = b; %#ok<AGROW>
    if any(strcmp(cl(i).wind, {'calm', 'vk05'}))
        b.main = 'std'; b.bank = {'kdall', 'kdhold'};
        conds(end + 1) = b; %#ok<AGROW>
    end
end
seeds = 92101:92108;                % dev seeds (pilot, N = 8 per cell)
e_stop = 1000;                      % [m] PLAN_ENV stop
end
