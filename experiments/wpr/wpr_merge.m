function res = wpr_merge(files, out_file)
%WPR_MERGE Merge WPR_MONTE_CARLO files (disjoint seed sets) into one, sorted by seed.
%   res = WPR_MERGE(files, out_file), files a cell array; out_file optional.
res = [];
for i = 1:numel(files)
    S = load(files{i});
    if isempty(res)
        res = S.res;
    else
        res.runs = [res.runs, S.res.runs];
    end
end
[~, o] = sort([res.runs.seed]);
res.runs = res.runs(o);
if numel(unique([res.runs.seed])) ~= numel(res.runs)
    error('wpr_merge:dup', 'Duplicate seeds.');
end
if nargin >= 2 && ~isempty(out_file)
    save(out_file, 'res', '-v7');
end
end
