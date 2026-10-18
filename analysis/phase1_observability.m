function res = phase1_observability(p, out_file)
%PHASE1_OBSERVABILITY Phase 1 of PLAN.md: observability at hover, cases (a)-(c),
%   plus the empirical Gramian of a +/-180 deg yaw sweep versus fixed yaw,
%   for every drag model in p.analysis.drag.
%   res = PHASE1_OBSERVABILITY(p, out_file) prints every result and saves res
%   to out_file (a .mat file under results/).
%
%   res.drag(k)                  one drag model (p.analysis.drag(k)):
%     .name, .gate, .d0, .D1, .D2
%     .hover                     evaluation point (OBS_HOVER_POINT)
%     .cases(i)                  name, sensors, rank, sv, null, summary (OBS_NULL_SUMMARY)
%     .gramian_fixed             OBS_EMPIRICAL_GRAMIAN with amplitude 0 + OBS_GRAMIAN_SUMMARY
%     .gramian_sweep             same with amplitude p.yaw.amp
%     .ba_info_rel               b_a information / largest Gramian eigenvalue, [fixed, sweep]

a = p.analysis;
res.params = p;
res.created = datestr(now, 'yyyy-mm-dd HH:MM:SS');
for k = 1:numel(a.drag)
    d = a.drag(k);
    fprintf('\n##### Drag model %d/%d: %s\n', k, numel(a.drag), d.name);
    fprintf('      D2 = diag(%s) N s^2/m^2, D1 = diag(%s) N s/m, d0 = [%s] N\n', ...
        num2str(diag(d.D2).', '%g '), num2str(diag(d.D1).', '%g '), num2str(d.d0.', '%g '));
    res.drag(k) = analyse_drag_model(with_drag(p, d), d);
end
print_summary(res.drag, a.gramian.null_tol);

if nargin > 1 && ~isempty(out_file)
    save(out_file, 'res');
    fprintf('\nSaved %s\n', out_file);
end
end

function v = analyse_drag_model(p, d)
% Hover point, symbolic cases and Gramians for the drag model already in p.drag.
a = p.analysis;
names = obs_state_names();
v.name = d.name;
v.gate = d.gate;
v.d0 = d.d0;
v.D1 = d.D1;
v.D2 = d.D2;

hp = obs_hover_point(p);
v.hover = hp;
fprintf('Hover equilibrium: |w| = %.2f m/s, heading %.1f deg, tilt %.2f deg, thrust %.3f N, |dv/dt| = %.1e\n', ...
    norm(hp.x0(17:19)), a.hover_yaw*180/pi, hp.tilt*180/pi, hp.T, hp.residual);

for i = 1:numel(a.cases)
    c = a.cases(i);
    t0 = tic;
    r = obs_symbolic(p, c, hp);
    s = obs_null_summary(r.null, a.null_tol);
    fprintf('\n%s  [%s]\n', c.name, strjoin(c.sensors, ', '));
    fprintf('  rank %d / %d   (%d x %d, %.0f s)\n', r.rank, numel(names), size(r.O, 1), size(r.O, 2), toc(t0));
    fprintf('  singular values, smallest 6: %s   (zero below %.0e x largest = %.2e)\n', ...
        sprintf('%.2e ', flipud(r.sv(end-5:end))), a.rank_tol, a.rank_tol*r.sv(1));
    fprintf('  unobservable directions: %d, of which %d in span{p_N, p_E, v_N+w_N, v_E+w_E} (no absolute reference)\n', ...
        s.dim, s.n_absolute);
    for j = 1:numel(s.lines)
        fprintf('  other unobservable direction: %s\n', s.lines{j});
    end
    fprintf('  b_a in the unobservable space: %s (largest b_a component %.2e)\n', ...
        yesno(s.ba_involved), s.ba_component);
    v.cases(i).name = c.name;
    v.cases(i).sensors = c.sensors;
    v.cases(i).yaw_rate = c.yaw_rate;
    v.cases(i).rank = r.rank;
    v.cases(i).sv = r.sv;
    v.cases(i).null = r.null;
    v.cases(i).O = r.O;
    v.cases(i).summary = s;
end

fprintf('\nEmpirical Gramian, hover, %.0f s (one +/-%.0f deg sweep at %.0f deg/s), sensors %s\n', ...
    4*p.yaw.amp/p.yaw.rate, p.yaw.amp*180/pi, p.yaw.rate*180/pi, strjoin(a.gramian.sensors, ', '));
amps = [0, p.yaw.amp];
labels = {'fixed yaw', sprintf('sweep +/-%.0f deg', p.yaw.amp*180/pi)};
for k = 1:2
    t0 = tic;
    G = obs_empirical_gramian(p, hp, amps(k));
    gs = obs_gramian_summary(G.W, a.gramian.null_tol);
    fprintf('  %-16s unobservable dim %d, absolute-only %s, b_a information %.3e = %s x largest eigenvalue (%.0f s)\n', ...
        labels{k}, gs.null_dim, yesno(gs.null_info.only_absolute), gs.ba_info_min, ...
        info_text(gs.ba_info_rel, a.gramian.null_tol), toc(t0));
    for j = 1:numel(gs.null_info.lines)
        fprintf('    other unobservable direction: %s\n', gs.null_info.lines{j});
    end
    G.summary = gs;
    if k == 1
        v.gramian_fixed = G;
    else
        v.gramian_sweep = G;
    end
end
fprintf('  tilt over the sweep: %.2f to %.2f deg\n', ...
    min(v.gramian_sweep.tilt)*180/pi, max(v.gramian_sweep.tilt)*180/pi);
v.ba_info_rel = [v.gramian_fixed.summary.ba_info_rel, v.gramian_sweep.summary.ba_info_rel];
end

function print_summary(drag, tol)
fprintf('\n##### Summary over drag models (rank of O at hover; Gramian over one sweep)\n');
fprintf('  %-42s %4s %4s %4s  %-14s %-12s %-11s %s\n', 'drag model', '(a)', '(b)', '(c)', ...
    'b_a null (b/c)', '(c) abs-only', 'Gram. null', 'Gram. b_a info / largest, fixed -> sweep');
for k = 1:numel(drag)
    v = drag(k);
    fprintf('  %-42s %4d %4d %4d  %-14s %-12s %-11s %s -> %s\n', v.name, ...
        v.cases(1).rank, v.cases(2).rank, v.cases(3).rank, ...
        [yesno(v.cases(2).summary.ba_involved) ' / ' yesno(v.cases(3).summary.ba_involved)], ...
        yesno(v.cases(3).summary.only_absolute), ...
        sprintf('%d -> %d', v.gramian_fixed.summary.null_dim, v.gramian_sweep.summary.null_dim), ...
        info_text(v.ba_info_rel(1), tol), info_text(v.ba_info_rel(2), tol));
end
end

function s = info_text(rel, tol)
% Relative information, or "0 (<tol)" when it is rounding noise.
if rel > tol
    s = sprintf('%.2e', rel);
else
    s = sprintf('0 (<%.0e)', tol);
end
end

function p = with_drag(p, d)
p.drag.d0 = d.d0;
p.drag.D1 = d.D1;
p.drag.D2 = d.D2;
end

function s = yesno(b)
if b
    s = 'yes';
else
    s = 'no';
end
end
