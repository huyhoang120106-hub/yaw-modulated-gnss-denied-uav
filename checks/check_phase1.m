function pass = check_phase1()
%CHECK_PHASE1 Phase 1 gate (PLAN.md): observability at hover.
%   PASS when, for the truth drag model (p.analysis.drag with gate = true),
%     (a) GPS, yaw rate 0: the observability matrix is rank deficient
%         (reproduces Chen & Bai: not observable at hover), and
%     (c) no GPS, yaw rate ~= 0: b_a lies outside the unobservable space.
%   Also printed for Gate 1 (not part of PASS): in (c) the unobservable space
%   holds only horizontal position and absolute wind; the Gramian comparison;
%   the same criteria for the other drag models (symmetric x = y, linear fit).
%   Writes results/phase1_observability.mat. Called without an output, FAIL
%   raises an error so `matlab -batch` exits with a non-zero status.

root = add_project_paths();
p = params_default();
fprintf('=== check_phase1 ===\n');
res = phase1_observability(p, fullfile(root, 'results', 'phase1_observability.mat'));

n = numel(obs_state_names());
pass = true;
for k = find([res.drag.gate])
    v = res.drag(k);
    [ok_a, ok_c] = criteria(v, n, p.analysis.null_tol);
    fprintf('\n--- Phase 1 criteria, drag model: %s ---\n', v.name);
    fprintf('  [%s] (a) rank deficient: rank %d < %d\n', tf(ok_a), v.cases(1).rank, n);
    fprintf('  [%s] (c) b_a outside the unobservable space: largest b_a component %.2e (limit %.0e)\n', ...
        tf(ok_c), v.cases(3).summary.ba_component, p.analysis.null_tol);
    fprintf('  [info] (b) b_a in the unobservable space: %s\n', yesno(v.cases(2).summary.ba_involved));
    fprintf('  [info] (c) unobservable space = horizontal position + absolute wind only: %s\n', ...
        yesno(v.cases(3).summary.only_absolute));
    fprintf('  [info] Gramian b_a information / largest eigenvalue: fixed yaw %.2e (observable %s), sweep %.2e (observable %s)\n', ...
        v.ba_info_rel(1), yesno(v.gramian_fixed.summary.ba_observable), ...
        v.ba_info_rel(2), yesno(v.gramian_sweep.summary.ba_observable));
    pass = pass && ok_a && ok_c;
end
fprintf('\n--- Same criteria, other drag models (logged, not part of PASS) ---\n');
for k = find(~[res.drag.gate])
    v = res.drag(k);
    [ok_a, ok_c] = criteria(v, n, p.analysis.null_tol);
    fprintf('  [info] %s: (a) rank %d < %d %s; (c) b_a outside %s (%.2e); (b) b_a in null %s; (c) absolute only %s; Gramian b_a observable fixed %s, sweep %s\n', ...
        v.name, v.cases(1).rank, n, yesno(ok_a), yesno(ok_c), v.cases(3).summary.ba_component, ...
        yesno(v.cases(2).summary.ba_involved), yesno(v.cases(3).summary.only_absolute), ...
        yesno(v.gramian_fixed.summary.ba_observable), yesno(v.gramian_sweep.summary.ba_observable));
end

if pass
    fprintf('check_phase1: PASS\n');
else
    fprintf('check_phase1: FAIL\n');
    if nargout == 0
        error('check_phase1:fail', 'Phase 1 check failed.');
    end
end
if nargout == 0
    clear pass
end
end

function [ok_a, ok_c] = criteria(v, n, tol)
ok_a = v.cases(1).rank < n;
ok_c = v.cases(3).summary.ba_component <= tol;
end

function s = tf(ok)
if ok
    s = 'PASS';
else
    s = 'FAIL';
end
end

function s = yesno(b)
if b
    s = 'yes';
else
    s = 'no';
end
end
