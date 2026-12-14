% TEST_CI_SUMMARY S5 run path (S5_criteria.md Section 5 item 5, bug L13): CI_SUMMARY names the flyer of a 3D file
%   <tag>_<flyer>_<seed>.mat (P3N_RUN; flyer names may hold an underscore: e0p_def), as it does for a 2D file
%   <prefix>_..._cl<flyer>_<seed>.mat, and still reads the 2D name unchanged. Planted files only, no flight.
root = add_project_paths();
addpath(fullfile(root, 'experiments', 'p2'));
tdir = tempname();
od = fullfile(tdir, 'in');
mkdir(od);
nm = {'s5f_e2cm_92651.mat', 's5f_e0p_def_92701.mat', 's5f_vbt_92751.mat', 'rn_seg_v5_tdb2a_Y0_cle2cm_92651.mat', ...
    'rn_seg_v5_tdb2a_Y0_cliaert_92663.mat'};
sd = [92651 92701 92751 92651 92663];
ent = [1 1 0 1 NaN];
for i = 1:numel(nm)
    r = struct('wall', 100 + i, 'seed', sd(i));
    if isnan(ent(i))
        r.mis = struct('mr', struct('leg', {}, 'entered', {}));
    else
        r.mis = struct('mr', struct('leg', 'nm', 'entered', ent(i) == 1));
    end
    save(fullfile(od, nm{i}), 'r', '-v7');
end
out = fullfile(tdir, 'ci_summary.md');
ci_summary(od, out);
fid = fopen(fullfile(tdir, 'ci_flights.csv'));
hd = strsplit(strtrim(fgetl(fid)), ',');
T = {};
while true
    l = fgetl(fid);
    if ~ischar(l)
        break;
    end
    T(end + 1, :) = strsplit(strtrim(l), ','); %#ok<AGROW>
end
fclose(fid);
assert(isequal(hd, {'file', 'prefix', 'flyer', 'seed', 'wall_s', 'entered'}));
assert(size(T, 1) == numel(nm));
for i = 1:numel(nm)
    j = find(strcmp(T(:, 1), nm{i}));
    assert(numel(j) == 1);
    want = {'s5f', 's5f', 's5f', 'rn', 'rn'};
    wf = {'e2cm', 'e0p_def', 'vbt', 'e2cm', 'iaert'};
    assert(strcmp(T{j, 2}, want{i}) && strcmp(T{j, 3}, wf{i}), '%s: prefix %s flyer %s, want %s %s', nm{i}, T{j, 2}, T{j, 3}, want{i}, wf{i});
    assert(str2double(T{j, 4}) == sd(i));
end
assert(~any(strcmp(T(:, 3), '?')), 'no flyer is named ?');
md = fileread(out);
assert(~isempty(strfind(md, '| s5f | e0p_def | 1 |')) && ~isempty(strfind(md, '| rn | iaert | 1 |')));
rmdir(tdir, 's');
disp('test_ci_summary: pass');
