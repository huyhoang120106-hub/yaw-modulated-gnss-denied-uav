function pass = check_phase0()
%CHECK_PHASE0 Phase 0 gate: the PLAN.md folder tree exists and params_default runs.
%   pass = CHECK_PHASE0() prints PASS/FAIL. Called without an output, a FAIL
%   raises an error so `matlab -batch` exits with a non-zero status.
%   Every value in config/params_default.m must cite a source or be tagged
%   ASSUMPTION or NO_SOURCE (PARAM_SOURCE_TAGS). Values that are still NaN
%   (set in a later phase) are listed but do not fail Phase 0.

root = add_project_paths();
pass = true;
fprintf('=== check_phase0 ===\n');

dirs = project_dirs();
for i = 1:numel(dirs)
    ok = exist(fullfile(root, dirs{i}), 'dir') == 7;
    fprintf('  [%s] folder %s\n', tf(ok), dirs{i});
    pass = pass && ok;
end
for f = {'PLAN.md', 'CLAUDE.md', '.gitignore'}
    ok = exist(fullfile(root, f{1}), 'file') == 2;
    fprintf('  [%s] file %s\n', tf(ok), f{1});
    pass = pass && ok;
end

try
    p = params_default();
    ok = isstruct(p) && isfield(p, 'uav') && p.uav.m > 0;
    fprintf('  [%s] params_default runs (m = %.3f kg)\n', tf(ok), p.uav.m);
    open_values = nan_fields(p, 'p');
    for i = 1:numel(open_values)
        fprintf('  [open] %s has no value yet (NaN)\n', open_values{i});
    end
catch err
    ok = false;
    fprintf('  [FAIL] params_default: %s\n', err.message);
end
pass = pass && ok;

[untagged, n_values] = param_source_tags(fullfile(root, 'config', 'params_default.m'));
ok = isempty(untagged) && n_values > 0;
fprintf('  [%s] params_default: %d values, each cites a SOURCE or is tagged ASSUMPTION / NO_SOURCE\n', ...
    tf(ok), n_values);
for i = 1:numel(untagged)
    fprintf('         no tag: %s\n', untagged{i});
end
pass = pass && ok;

if pass
    fprintf('check_phase0: PASS\n');
else
    fprintf('check_phase0: FAIL\n');
    if nargout == 0
        error('check_phase0:fail', 'Phase 0 check failed.');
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

function names = nan_fields(s, prefix)
names = {};
f = fieldnames(s);
for i = 1:numel(f)
    v = s.(f{i});
    name = [prefix '.' f{i}];
    if isstruct(v) && isscalar(v)
        names = [names, nan_fields(v, name)]; %#ok<AGROW>
    elseif isnumeric(v) && any(isnan(v(:)))
        names{end+1} = name; %#ok<AGROW>
    end
end
end
