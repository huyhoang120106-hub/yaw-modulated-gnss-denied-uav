function run_s5_tests()
% RUN_S5_TESTS Run every S5 unit-test file as one whole script on MATLAB R2022b (workflow tests.yml).
% The S5 tests share variables between their %% sections, as validated with `run` in Octave, so runtests (which
% runs each section on its own) does not apply until they are restructured (bug L14). Each file runs in its own
% function workspace; the job fails if any file errors.
root = fileparts(fileparts(mfilename('fullpath')));
f = [dir(fullfile(root, 'tests', 'test_p3n_*.m')); dir(fullfile(root, 'tests', 'test_e3*.m')); ...
     dir(fullfile(root, 'tests', 'test_akf3*.m'))];
bad = {};
for i = 1:numel(f)
    t0 = tic;
    try
        run_one(fullfile(f(i).folder, f(i).name));
        fprintf('PASS %-28s %7.1f s\n', f(i).name, toc(t0));
    catch err
        fprintf('FAIL %-28s %7.1f s  %s\n', f(i).name, toc(t0), err.message);
        bad{end + 1} = f(i).name; %#ok<AGROW>
    end
    close all force;
end
fprintf('S5 tests: %d files, %d failed\n', numel(f), numel(bad));
if ~isempty(bad)
    error('run_s5_tests:fail', 'failed: %s', strjoin(bad, ', '));
end
end

function run_one(file)
run(file);
end
