function U = wp1bs_units(p, s)
%WP1BS_UNITS (platform, trajectory) units of WP1b-sourced.
%   U = WP1BS_UNITS(p, s), s = WP1BS_PARAMS(p). P1 and P2: the six WP1b
%   trajectories (WP1B_TRAJECTORIES), the circle and figure-eight chosen with the
%   WP1b rule for THAT platform's drag (bank depends on it). P3 (cross-check of
%   the drag-to-mass ratio only): A0, M2-60 and the aggressive curve.
%   U(i).name, plat, traj (an element of WP1B_TRAJECTORIES).
U = struct('name', {}, 'plat', {}, 'traj', {});
for pl = s.plat
    m = wp1bs_model_params(p, s.w.b, pl);
    T = wp1b_trajectories(p, s.w, m);
    if strcmp(pl.name, 'P3')
        T = T(ismember({T.name}, {'A0', 'M2-60', 'aggressive-nose'}));
    end
    for t = T
        U(end+1) = struct('name', [pl.name, '-', t.name], 'plat', pl.name, 'traj', t); %#ok<AGROW>
    end
end
end
