% Script-based test of the stage A1c evaluator (analysis/staged/A1c_criteria.md, T7).
root = fileparts(fileparts(mfilename('fullpath')));
addpath(fullfile(root, 'checks'));
add_project_paths();
for d = {'wpr', 'wpn'}
    addpath(fullfile(root, 'experiments', d{1}));
end
p = params_default();
w = wpr_params(p);
n = wpn_params(p);
c = sk8_px4_params(p);
p = wpn_sk8px4(p, w, c, 'WORST');
P = a1b_params(p, c, n, 5, [-4; 6], 1.0);
P.T_pre = 100;
P.T_post = 60;
A = a1b_bound(P, [], [20 50], 4000, 7);   % 4000 paths: MC noise of a median ~0.6 s (400 failed at 2 s)
B = a1c_eval(P, P, [], [20 50], 4000, 7);
rel = max(abs(A.Ppp(:) - B.Ppp(:)))/max(abs(A.Ppp(:)));
assert(rel < 1e-6, 'T7 covariance: rel %g', rel);
assert(all(abs(A.Tmed - B.Tmed) <= 1), 'T7 escape: %s vs %s', mat2str(A.Tmed), mat2str(B.Tmed));
P.scale_on = 1;
A = a1b_bound(P, [], [20 50], 50, 7);   % scale states run (n = 25)
assert(all(isfinite(A.Ppp(:))));
disp('test_a1c: pass');
