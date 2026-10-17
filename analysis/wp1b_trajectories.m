function T = wp1b_trajectories(p, w, m)
%WP1B_TRAJECTORIES Trajectories of WP1b (decision_criterion_wp1b.md).
%   T = WP1B_TRAJECTORIES(p, w, m): name, desc, cs (BND_TRAJ case), V, R
%   (b.traj.V / R used by the path), ref (true for the references A0, M2-60,
%   M2-120). The circle and figure-eight speed and radius come from
%   WP1B_SELECT_TRAJ (error if none is feasible).
b = w.b;
T = struct('name', {}, 'desc', {}, 'cs', {}, 'V', {}, 'R', {}, 'ref', {});
hc = @(traj, Ts) struct('traj', traj, 'heading', 'fixed', 'T_sweep', Ts, 'angle', 0);
pc = @(traj) struct('traj', traj, 'heading', 'nose', 'T_sweep', 0, 'angle', 0);
T(end+1) = struct('name', 'A0', 'desc', 'hover, heading 0 (WP1 baseline)', 'cs', hc('hover', 0), 'V', b.traj.V, 'R', b.traj.R, 'ref', true);
T(end+1) = struct('name', 'M2-60', 'desc', 'hover + yaw sweeps for 60 s (WP1)', 'cs', hc('sweep', 60), 'V', b.traj.V, 'R', b.traj.R, 'ref', true);
T(end+1) = struct('name', 'M2-120', 'desc', sprintf('hover + yaw sweeps for %g s', w.sweep_T_persistent), ...
    'cs', hc('sweep', w.sweep_T_persistent), 'V', b.traj.V, 'R', b.traj.R, 'ref', true);
for k = {'circle', 'fig8'}
    sel = wp1b_select_traj(p, w, m, k{1});
    if isempty(sel)
        error('wp1b_trajectories:infeasible', 'No feasible %s on the grid.', k{1});
    end
    T(end+1) = struct('name', sprintf('%s-nose-V%g-R%g', k{1}, sel.V, sel.R), ...
        'desc', sprintf('%s R = %g m at %g m/s, nose forward (bank %.1f deg)', k{1}, sel.R, sel.V, sel.feas.bank*180/pi), ...
        'cs', pc(k{1}), 'V', sel.V, 'R', sel.R, 'ref', false); %#ok<AGROW>
end
T(end+1) = struct('name', 'aggressive-nose', 'desc', sprintf('speed %g +/- %g m/s, course rate up to %g rad/s, nose forward (WP1 best)', ...
    b.traj.V, b.traj.aggr_dV, b.traj.aggr_rate), 'cs', pc('aggressive'), 'V', b.traj.V, 'R', b.traj.R, 'ref', false);
end
