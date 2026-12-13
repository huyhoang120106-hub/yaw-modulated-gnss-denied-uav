% TEST_E3X_ISOLATION Stage S5, FIX-2b: static check that the estimator files of e3x never name the truth.
%   Greps estimator/e3x_*.m, estimator/akf3_*.m and estimator/e3g_pre.m (code outside comments) for 'truth', 'truth_drag', 'p3n_params',
%   'x_true'. The estimator receives only n3.e3x from the caller. No random draw.
root = add_project_paths();
names = {'truth', 'truth_drag', 'p3n_params', 'x_true'};
files = dir(fullfile(root, 'estimator', 'e3x_*.m'));
fa = dir(fullfile(root, 'estimator', 'akf3_*.m'));       % ticket T-A: the competitors on e3x
assert(numel(fa) >= 5);
files = [{files.name}, {fa.name}, {'e3g_pre.m'}];
assert(numel(files) >= 8);
nhit = 0;
for i = 1:numel(files)
    lines = regexp(fileread(fullfile(root, 'estimator', files{i})), '\r?\n', 'split');
    for j = 1:numel(lines)
        code = lines{j};
        k = strfind(code, '%');
        if ~isempty(k)
            code = code(1:k(1) - 1);
        end
        for q = 1:numel(names)
            if ~isempty(strfind(code, names{q}))
                nhit = nhit + 1;
                fprintf('truth isolation: %s line %d names ''%s'': %s\n', files{i}, j, names{q}, strtrim(lines{j}));
            end
        end
    end
end
fprintf('test_e3x_isolation: %d files, %d hits\n', numel(files), nhit);
assert(nhit == 0);
disp('test_e3x_isolation: pass');
