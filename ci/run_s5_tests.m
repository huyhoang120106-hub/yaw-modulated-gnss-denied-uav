function run_s5_tests()
% RUN_S5_TESTS Run every S5 unit-test file with runtests on MATLAB R2022b (workflow tests.yml) and fail the job if any test failed.
% The S5 test files keep their shared setup in the preamble (before the first %% section), so every section runs alone under
% runtests (bug L14, fixed). Each file is run in turn so that one failing file does not hide the others; the results are
% collected and checked together with assertSuccess.
root = fileparts(fileparts(mfilename('fullpath')));
f = [dir(fullfile(root, 'tests', 'test_p3n_*.m')); dir(fullfile(root, 'tests', 'test_e3*.m')); ...
     dir(fullfile(root, 'tests', 'test_akf3*.m')); dir(fullfile(root, 'tests', 'test_e5x*.m')); dir(fullfile(root, 'tests', 'test_akf5*.m')); dir(fullfile(root, 'tests', 'test_ci_summary.m'))];
all_results = [];
for i = 1:numel(f)
    t0 = tic;
    res = runtests(fullfile(f(i).folder, f(i).name));
    fprintf('%-4s %-28s %3d tests, %d failed, %d incomplete, %7.1f s\n', ternary(all([res.Passed]), 'PASS', 'FAIL'), f(i).name, ...
        numel(res), sum([res.Failed]), sum([res.Incomplete]), toc(t0));
    all_results = [all_results, res]; %#ok<AGROW>
    close all force;
end
fprintf('S5 tests: %d files, %d tests, %d failed, %d incomplete\n', numel(f), numel(all_results), sum([all_results.Failed]), ...
    sum([all_results.Incomplete]));
assertSuccess(all_results);
end

function s = ternary(c, a, b)
if c
    s = a;
else
    s = b;
end
end
