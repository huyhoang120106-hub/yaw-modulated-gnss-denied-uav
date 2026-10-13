function res = phase1_observability(p, out_file)
%PHASE1_OBSERVABILITY Phase 1 of PLAN.md: observability at hover, cases (a)-(c),
%   plus the empirical Gramian of a +/-180 deg yaw sweep versus fixed yaw.
%   res = PHASE1_OBSERVABILITY(p, out_file) prints every result and saves res
%   to out_file (a .mat file under results/).
%
%   res.hover            evaluation point (OBS_HOVER_POINT)
%   res.cases(i)         name, sensors, rank, sv, null, summary (OBS_NULL_SUMMARY)
%   res.gramian_fixed    OBS_EMPIRICAL_GRAMIAN with amplitude 0 + OBS_GRAMIAN_SUMMARY
%   res.gramian_sweep    same with amplitude p.yaw.amp

a = p.analysis;
names = obs_state_names();
res.params = p;
res.created = datestr(now, 'yyyy-mm-dd HH:MM:SS');

hp = obs_hover_point(p);
res.hover = hp;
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
    res.cases(i).name = c.name;
    res.cases(i).sensors = c.sensors;
    res.cases(i).yaw_rate = c.yaw_rate;
    res.cases(i).rank = r.rank;
    res.cases(i).sv = r.sv;
    res.cases(i).null = r.null;
    res.cases(i).O = r.O;
    res.cases(i).summary = s;
end

fprintf('\nEmpirical Gramian, hover, %.0f s (one +/-%.0f deg sweep at %.0f deg/s), sensors %s\n', ...
    4*p.yaw.amp/p.yaw.rate, p.yaw.amp*180/pi, p.yaw.rate*180/pi, strjoin(a.gramian.sensors, ', '));
amps = [0, p.yaw.amp];
labels = {'fixed yaw', sprintf('sweep +/-%.0f deg', p.yaw.amp*180/pi)};
for k = 1:2
    t0 = tic;
    G = obs_empirical_gramian(p, hp, amps(k));
    gs = obs_gramian_summary(G.W, a.gramian.null_tol);
    fprintf('  %-16s unobservable dim %d, absolute-only %s, b_a information %.3e (%.0f s)\n', ...
        labels{k}, gs.null_dim, yesno(gs.null_info.only_absolute), gs.ba_info_min, toc(t0));
    for j = 1:numel(gs.null_info.lines)
        fprintf('    other unobservable direction: %s\n', gs.null_info.lines{j});
    end
    G.summary = gs;
    if k == 1
        res.gramian_fixed = G;
    else
        res.gramian_sweep = G;
    end
end
fprintf('  b_a information, sweep / fixed: %.3g\n', ...
    res.gramian_sweep.summary.ba_info_min/max(res.gramian_fixed.summary.ba_info_min, realmin));

if nargin > 1 && ~isempty(out_file)
    save(out_file, 'res');
    fprintf('\nSaved %s\n', out_file);
end
end

function s = yesno(b)
if b
    s = 'yes';
else
    s = 'no';
end
end
