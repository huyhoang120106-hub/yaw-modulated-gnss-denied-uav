% TEST_RN_PRE Stage RN interim part (RN_criteria.md revision 11 "interim"): RN_PRE_SEEDS gives 15 of RN's segments,
% 5 per wind class, each on a different wind day, as its rule states. Script-based (runs in Octave with run).
root = add_project_paths();
addpath(fullfile(root, 'experiments', 'p2'));
s = rn_pre_seeds();
[conds, seeds] = s3_cells('rn');
assert(numel(s) == 15 && numel(unique(s)) == 15 && all(ismember(s, seeds)), 'test_rn_pre: 15 distinct RN segments');
fid = fopen(fullfile(root, 'data', 's3_segments.csv'));
C = textscan(fid, '%f %f %s %s %s %s %f %f %f %f %s', 'Delimiter', ',', 'HeaderLines', 1);
fclose(fid);
[tf, k] = ismember(s, C{1});
assert(all(tf), 'test_rn_pre: segments missing in s3_segments.csv');
cls = C{3}(k);
day = strcat(C{5}(k), '_', C{6}(k));
for c = {'light', 'moderate', 'strong'}
    assert(sum(strcmp(cls, c{1})) == 5, 'test_rn_pre: want 5 %s segments', c{1});
end
assert(numel(unique(day)) == 15, 'test_rn_pre: the 15 segments must be on 15 different wind days');
disp('test_rn_pre: pass');
