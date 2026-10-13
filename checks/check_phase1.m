function pass = check_phase1()
%CHECK_PHASE1 Phase 1 gate (PLAN.md): observability at hover.
%   PASS when
%     (a) GPS, yaw rate 0: the observability matrix is rank deficient
%         (reproduces Chen & Bai: not observable at hover), and
%     (c) no GPS, yaw rate ~= 0: b_a lies outside the unobservable space.
%   Also printed for Gate 1 (not part of PASS): in (c) the unobservable space
%   holds only horizontal position and absolute wind; the Gramian comparison.
%   Writes results/phase1_observability.mat. Called without an output, FAIL
%   raises an error so `matlab -batch` exits with a non-zero status.

root = add_project_paths();
p = params_default();
fprintf('=== check_phase1 ===\n');
res = phase1_observability(p, fullfile(root, 'results', 'phase1_observability.mat'));

n = numel(obs_state_names());
ca = res.cases(1);
cc = res.cases(3);
ok_a = ca.rank < n;
ok_c = ~cc.summary.ba_involved;

fprintf('\n--- Phase 1 criteria ---\n');
fprintf('  [%s] (a) rank deficient: rank %d < %d\n', tf(ok_a), ca.rank, n);
fprintf('  [%s] (c) b_a outside the unobservable space: largest b_a component %.2e (limit %.0e)\n', ...
    tf(ok_c), cc.summary.ba_component, p.analysis.null_tol);
fprintf('  [info] (b) b_a in the unobservable space: %s\n', yesno(res.cases(2).summary.ba_involved));
fprintf('  [info] (c) unobservable space = horizontal position + absolute wind only: %s\n', ...
    yesno(cc.summary.only_absolute));
fprintf('  [info] Gramian b_a information, sweep / fixed: %.3g\n', ...
    res.gramian_sweep.summary.ba_info_min/max(res.gramian_fixed.summary.ba_info_min, realmin));

pass = ok_a && ok_c;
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
