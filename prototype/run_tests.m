function run_tests()
%RUN_TESTS Run every test in tests/ and fail loudly if any fails.
%   MATLAB:  matlab -batch "run_tests"
%   Octave:  octave --no-gui --eval "run_tests"
%   Each test is a function test_*.m that throws on failure.

setup_paths();
tests = {'test_so3', 'test_meas_jacobians', 'test_transition', 'test_dryden', ...
         'test_closed_loop_truth', 'test_observability_hover', 'test_eskf_consistency'};
failed = {};
for i = 1:numel(tests)
    t0 = tic;
    try
        feval(tests{i});
        fprintf('PASS  %-28s (%.1f s)\n', tests{i}, toc(t0));
    catch err
        fprintf('FAIL  %-28s %s\n', tests{i}, err.message);
        failed{end+1} = tests{i}; %#ok<AGROW>
    end
end
if isempty(failed)
    fprintf('All %d tests passed.\n', numel(tests));
else
    error('run_tests:failed', '%d test(s) failed: %s', numel(failed), strjoin(failed, ', '));
end
end
