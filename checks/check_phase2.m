function pass = check_phase2(in_file)
%CHECK_PHASE2 Phase 2 gate (PLAN.md Gate 2): 2D prototype, Monte Carlo.
%   PASS when, at q.t_gate = 60 s after t_loss (q = p.proto2d),
%     (1) configuration 'main' (IMU errors drawn per run):
%         RMS TSE(fixed yaw) / RMS TSE(alternating) >= q.gate.tse_ratio_min (1.5);
%     (2) configuration 'sg_gate' (every gyro scale factor q.gate.sg = 0.5%):
%         RMS TSE(one-way) > RMS TSE(alternating);
%     (3) configuration 'main', policy q.gate.nees_policy (alternating): the
%         mean NEES of horizontal position and velocity over the runs lies in
%         the two-sided chi^2 band (q.gate.nees_conf) for at least
%         q.gate.nees_frac_min of the log samples in q.gate.nees_window.
%   RMS is over the runs. Also printed (not part of PASS): TSE, NSE, FTE at
%   30/60/120 s, NEES of the other policies and of the GNSS phase, residual
%   accelerometer bias at t_loss, the fixed/alternating ratio of the draft
%   (PLAN.md: about 2.5).
%
%   CHECK_PHASE2() runs PHASE2_MONTE_CARLO on the report seeds
%   q.mc.seed0 + (0:q.mc.runs-1) and writes results/phase2_proto2d.mat.
%   CHECK_PHASE2(in_file) evaluates an existing results file instead; its
%   parameters must equal params_default() and it must hold q.mc.runs runs.
%   Called without an output, FAIL raises an error (non-zero exit of matlab -batch).

root = add_project_paths();
p = params_default();
q = p.proto2d;
g = q.gate;
fprintf('=== check_phase2 ===\n');
seeds = q.mc.seed0 + (0:q.mc.runs - 1);
if nargin < 1 || isempty(in_file)
    out_file = fullfile(root, 'results', 'phase2_proto2d.mat');
    fprintf('Monte Carlo: %d runs x (%d configurations, %d policy runs per seed)\n', ...
        numel(seeds), numel(q.configs), sum(cellfun(@numel, {q.configs.policies})));
    res = phase2_monte_carlo(p, seeds, out_file);
else
    S = load(in_file);
    res = S.res;
    fprintf('Results file %s (created %s)\n', in_file, res.created);
end
pass = true;
ok = isequaln(res.params, p);
fprintf('  [%s] results made with the current params_default\n', tf(ok));
pass = pass && ok;
ok = isequal(sort(res.seeds), seeds);
fprintf('  [%s] report seeds %d..%d (N = %d)\n', tf(ok), seeds(1), seeds(end), numel(seeds));
pass = pass && ok;

s = phase2_summary(res);
print_tables(s, q);

cm = find(strcmp({s.config.name}, 'main'));
cs = find(strcmp({s.config.name}, 'sg_gate'));
ig = numel(s.t_eval);
pm = s.config(cm).policy;
ps = s.config(cs).policy;
fix = pm(strcmp({pm.name}, 'fixed'));
alt = pm(strcmp({pm.name}, 'alternating'));
ratio = fix.tse(ig, 1)/alt.tse(ig, 1);
ok1 = ratio >= g.tse_ratio_min;
one_s = ps(strcmp({ps.name}, 'oneway'));
alt_s = ps(strcmp({ps.name}, 'alternating'));
ok2 = one_s.tse(ig, 1) > alt_s.tse(ig, 1);
pn = pm(strcmp({pm.name}, g.nees_policy));
ok3 = pn.nees_frac >= g.nees_frac_min;
fprintf('\n--- Gate 2 (PLAN.md), %.0f s after t_loss, N = %d ---\n', q.t_gate, s.N);
fprintf('  [%s] (1) main: RMS TSE fixed / alternating = %.2f / %.2f m = %.2f (>= %.2f)\n', ...
    tf(ok1), fix.tse(ig, 1), alt.tse(ig, 1), ratio, g.tse_ratio_min);
fprintf('  [%s] (2) S_g = %.1f%%: RMS TSE one-way %.2f m > alternating %.2f m (ratio %.2f)\n', ...
    tf(ok2), 100*g.sg, one_s.tse(ig, 1), alt_s.tse(ig, 1), one_s.tse(ig, 1)/alt_s.tse(ig, 1));
fprintf('  [%s] (3) main, %s: mean NEES in [%.2f, %.2f] for %.0f%% of the samples in (%g, %g] s (>= %.0f%%)\n', ...
    tf(ok3), g.nees_policy, s.nees_band, 100*pn.nees_frac, g.nees_window, 100*g.nees_frac_min);
fprintf('  [info] draft result (PLAN.md): drift reduced about 2.5x; here fixed/alternating at %.0f s: %.2f\n', ...
    q.t_gate, ratio);
pass = pass && ok1 && ok2 && ok3;

if pass
    fprintf('check_phase2: PASS\n');
else
    fprintf('check_phase2: FAIL\n');
    if nargout == 0
        error('check_phase2:fail', 'Phase 2 check failed.');
    end
end
if nargout == 0
    clear pass
end
end

function print_tables(s, q)
labels = arrayfun(@(t) sprintf('%g s', t), s.t_eval(1:numel(q.t_report)), 'UniformOutput', false);
for c = 1:numel(s.config)
    fprintf('\n--- configuration %s: RMS / median / 95th pct over %d runs [m] ---\n', s.config(c).name, s.N);
    fprintf('  %-12s %-5s', 'policy', '');
    fprintf(' %-22s', labels{:});
    fprintf('\n');
    for j = 1:numel(s.config(c).policy)
        v = s.config(c).policy(j);
        for m = {'tse', 'nse', 'fte'}
            fprintf('  %-12s %-5s', v.name, upper(m{1}));
            X = v.(m{1});
            for i = 1:numel(q.t_report)
                fprintf(' %6.2f %6.2f %7.2f  ', X(i, :));
            end
            fprintf('\n');
        end
        fprintf('  %-12s NEES in band: outage %.0f%% (mean %.2f), GNSS phase %.0f%%; |b_a residual| at t_loss rms %.4f m/s^2\n', ...
            v.name, 100*v.nees_frac, v.anees_mean_window, 100*v.nees_frac_gnss, v.ba_resid_rms);
    end
end
end

function s = tf(ok)
if ok
    s = 'PASS';
else
    s = 'FAIL';
end
end
