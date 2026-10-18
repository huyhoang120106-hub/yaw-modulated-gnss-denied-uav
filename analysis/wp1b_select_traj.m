function [sel, grid] = wp1b_select_traj(p, w, m, kind)
%WP1B_SELECT_TRAJ Feasible nose-forward circle or figure-eight of WP1b (rule fixed in decision_criterion_wp1b.md).
%   [sel, grid] = WP1B_SELECT_TRAJ(p, w, m, kind), kind 'circle' or 'fig8'.
%   On the grid w.traj_V x w.traj_R, keeps the feasible pair (BND_NOMINAL:
%   bank, acceleration, vertical excursion) with the largest heading rate V/R,
%   ties to the larger V. sel.V, sel.R, sel.feas, sel.cost; sel is empty if no
%   pair is feasible. grid(i, j) has V, R, bank [rad], acc, ok for every pair.
b = w.b;
cs = struct('traj', kind, 'heading', 'nose', 'T_sweep', 0, 'angle', 0);
grid = struct('V', {}, 'R', {}, 'bank', {}, 'acc', {}, 'ok', {});
best = [];
for i = 1:numel(w.traj_V)
    for j = 1:numel(w.traj_R)
        bb = b;
        bb.traj.V = w.traj_V(i);
        bb.traj.R = w.traj_R(j);
        nom = bnd_nominal(p, bb, cs, m);
        g = struct('V', bb.traj.V, 'R', bb.traj.R, 'bank', nom.feas.bank, 'acc', nom.feas.acc, 'ok', nom.feas.ok);
        grid(i, j) = g;
        if g.ok
            rate = g.V/g.R;
            if isempty(best) || rate > best.rate + 1e-12 || (abs(rate - best.rate) <= 1e-12 && g.V > best.V)
                best = struct('V', g.V, 'R', g.R, 'rate', rate, 'feas', nom.feas, 'cost', nom.cost);
            end
        end
    end
end
sel = best;
end
