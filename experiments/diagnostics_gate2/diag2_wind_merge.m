function res = diag2_wind_merge(files, out_file)
%DIAG2_WIND_MERGE Join DIAG2_WIND_SWEEP results run over disjoint cells.
%   res = DIAG2_WIND_MERGE(files, out_file), files a cell array of .mat files
%   from the same parameters and seeds; only the cells each file finished
%   (res.done) are taken. Saves the joined result when out_file is given.
for i = 1:numel(files)
    S = load(files{i});
    if i == 1
        res = S.res;
        res.idx = res.done;
        continue;
    end
    assert(isequal(S.res.seeds, res.seeds) && isequal(S.res.t, res.t), ...
        'diag2_wind_merge: files differ in seeds or log times');
    assert(isempty(intersect(S.res.done, res.done)), 'diag2_wind_merge: cells overlap');
    for c = S.res.done
        res.cell(c) = S.res.cell(c);
    end
    res.done = sort([res.done, S.res.done]);
    res.idx = res.done;
end
if nargin > 1 && ~isempty(out_file)
    save(out_file, 'res', '-v7');
    fprintf('Saved %s\n', out_file);
end
end
