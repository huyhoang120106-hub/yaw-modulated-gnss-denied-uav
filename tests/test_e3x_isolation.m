% TEST_E3X_ISOLATION Stage S5, FIX-2b and S5_criteria.md C4a: static check that the estimator files of S5 never name the truth.
%   Greps (code outside comments) for 'truth', 'truth_drag', 'p3n_params', 'x_true' in estimator/e3x_*.m, akf3_*.m, e3g_pre.m (FIX-2b) and,
%   added for check C4a, estimator/e3_dragfit*.m, e3_air_velocity.m, e3_wind_law_v.m (when it exists), e3p_*.m and the E2 v3 files e3_vbz_fixed.m, e2_v3_noise.m, e2_wind_law_v3.m. The estimator
%   receives only n3.e3x / n3.e3p from the caller. No random draw. A planted file with each name must be found by the same scan.
root = add_project_paths();
names = {'truth', 'truth_drag', 'p3n_params', 'x_true'};
est = fullfile(root, 'estimator');
files = dir(fullfile(est, 'e3x_*.m'));
fa = dir(fullfile(est, 'akf3_*.m'));       % ticket T-A: the competitors on e3x
assert(numel(fa) >= 5);
fd = dir(fullfile(est, 'e3_dragfit*.m'));  % the drag fits of the calibrating flyers (C4a)
assert(numel(fd) >= 3);
fp = dir(fullfile(est, 'e3p_*.m'));        % the PX4 EKF2-class filter (C4a)
assert(numel(fp) >= 8);
files = [{files.name}, {fa.name}, {fd.name}, {fp.name}, {'e3g_pre.m', 'e3_air_velocity.m'}];
if exist(fullfile(est, 'e3_wind_law_v.m'), 'file')
    files{end + 1} = 'e3_wind_law_v.m';
end
fv3 = {'e3_vbz_fixed.m', 'e2_v3_noise.m', 'e2_wind_law_v3.m'};    % E2 v3 (L28 fix): sensor-only vbz, known noise, law fit with known noise
files = [files, fv3];
assert(numel(files) >= 30);
assert(all(cellfun(@(f) exist(fullfile(est, f), 'file') == 2, files)), 'a listed estimator file does not exist');
assert(all(ismember({'e3_dragfit.m', 'e3_dragfit_res.m', 'e3_dragfit_sm.m', 'e3_air_velocity.m', 'e3p_step.m', 'e3p_cal.m'}, files)));
% the real files (pass 1: no hit) and a planted file naming each truth word (pass 2: every name found)
tdir = tempname();
mkdir(tdir);
pf = fullfile(tdir, 'planted.m');
fid = fopen(pf, 'w');
fprintf(fid, 'function y = planted(a)\ny = a.truth + a.truth_drag + p3n_params + x_true; %% truth in a comment is ignored\nend\n');
fclose(fid);
sets = {{est, files}, {tdir, {'planted.m'}}};
nhit = zeros(1, 2);
for ps = 1:2
    dd = sets{ps}{1};
    fl = sets{ps}{2};
    for i = 1:numel(fl)
        lines = regexp(fileread(fullfile(dd, fl{i})), '\r?\n', 'split');
        for j = 1:numel(lines)
            code = lines{j};
            k = strfind(code, '%');
            if ~isempty(k)
                code = code(1:k(1) - 1);
            end
            for q = 1:numel(names)
                if ~isempty(strfind(code, names{q}))
                    nhit(ps) = nhit(ps) + 1;
                    if ps == 1
                        fprintf('truth isolation: %s line %d names ''%s'': %s\n', fl{i}, j, names{q}, strtrim(lines{j}));
                    end
                end
            end
        end
    end
end
delete(pf);
rmdir(tdir);
fprintf('test_e3x_isolation: %d files, %d hits; the detector finds %d on the planted file\n', numel(files), nhit(1), nhit(2));
assert(nhit(2) == 4, 'the detector must find the 4 planted names, one hit per name on the line');
assert(nhit(1) == 0);
disp('test_e3x_isolation: pass');
