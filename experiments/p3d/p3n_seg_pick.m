function [sr, Bk, cache] = p3n_seg_pick(S, seed, cache)
%P3N_SEG_PICK The segment row and wind arrays of one seed of a set (S from P3N_SEG_SET); ticket T3.
%   [sr, Bk, cache] = P3N_SEG_PICK(S, seed, cache): sr is the table row of the seed, Bk the wind struct (segs_cms, fs, ...)
%   that P3N_WIND_SEG reads with sr.row. Set 's3': one file, sr.row is the table row (unchanged). By-class sets ('s7', 's8'):
%   the file of the row's class is loaded (cache, a struct by class, avoids reloading) and sr.row is made the row INSIDE that
%   file (table row minus the first row of the class); the table row itself stays in tab(i).row for the result file.
%   A row of a test set ('s8') also gets sr.released = true.
%   Errors: p3n_seg_pick:seed (seed outside the set's range or not in its table), p3n_seg_pick:rows (class rows not
%   contiguous or not the size of the file).
if nargin < 3 || isempty(cache)
    cache = struct();
end
cs = S.cfg;
assert(isscalar(seed) && seed >= cs.seeds(1) && seed <= cs.seeds(2), 'p3n_seg_pick:seed', ...
    'seed %d is outside the %s range [%d %d]', seed, S.set, cs.seeds(1), cs.seeds(2));
i = find([S.tab.seed] == seed);
assert(numel(i) == 1, 'p3n_seg_pick:seed', 'seed %d has no segment in the %s table', seed, S.set);
sr = S.tab(i);
if strcmp(cs.kind, 'test')
    sr.released = true;            % P3N_SEG_SET opened this set, so its release file exists; P3N_WIND_SEG refuses a test row without this mark
end
if ~cs.by_class
    if ~isfield(cache, 'all')
        cache.all = load(fullfile(S.dir, cs.win));
    end
    Bk = cache.all;
    return;
end
k = sr.class;
if ~isfield(cache, k)
    cache.(k) = load(fullfile(S.dir, sprintf(cs.win, k)));
end
Bk = cache.(k);
rows = [S.tab(strcmp({S.tab.class}, k)).row];
assert(isequal(rows, rows(1):rows(end)) && numel(rows) == size(Bk.segs_cms, 1), 'p3n_seg_pick:rows', ...
    'class %s rows are not contiguous or not the %d segments of its file', k, size(Bk.segs_cms, 1));
sr.row = sr.row - rows(1) + 1;
end
