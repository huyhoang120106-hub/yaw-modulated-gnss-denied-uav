% TEST_E2_PIPELINE E2 analysis on planted effects (analysis/staged/err/E2_criteria.md): fake result
% files where sC = 1.5 sA = 1.5 sB, the burst equals sC, the delay costs 20 %, and sC recovers half
% of the log gain of a 2x bias-at-loss oracle; the check must return these.
root = add_project_paths();
addpath(fullfile(root, 'experiments', 'p2'));
addpath(fullfile(root, 'checks'));
od = fullfile(root, 'results', 'err');
if ~exist(od, 'dir')
    mkdir(od);
end
delete(fullfile(od, 'e2_tst_*.mat'));
rs = rand_stream(9);
A = e2_arms();
gain = struct('F', 1, 'sA', sqrt(2)/1.5, 'sB', sqrt(2)/1.5, 'sC', sqrt(2), 'sCb', sqrt(2), 'sCd', sqrt(2)*0.8, ...
    'FOb', 2, 'FOw', 1, 'sCOb', 2*1.1);
for i = 1:60
    Lf = 50 + 10*stream_randn(rs, 1, 2);
    for a = {A.name}
        e = exp(0.02*stream_randn(rs, 1, 2));
        r = struct('infeasible', false, 'mis', struct('S0', struct('Lc', num2cell(gain.(a{1})*Lf.*e))));
        save(fullfile(od, sprintf('e2_tst_%s_%d.mat', a{1}, i)), 'r', '-v7');
    end
end
R = check_e2('tst');
assert(R.n == 60);
assert(R.pass.P5_sA && R.pass.P5_sB && R.pass.burst, 'planted P5 / burst not found');
assert(all(abs(R.cmp.sCd_sC(:, 1) - 0.8) < 0.03), 'delay ratio');
assert(all(abs(R.recovered - 0.5) < 0.05), 'recovered fraction');
delete(fullfile(od, 'e2_tst_*.mat'));
delete(fullfile(root, 'results', 'e2_tst_summary.mat'));
disp('test_e2_pipeline: pass');
