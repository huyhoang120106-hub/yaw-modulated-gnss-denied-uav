function res = bnd_merge(files, out_file)
%BND_MERGE Merge BND_RUN parts (cell array of files) into one result, in case order.
%   res = BND_MERGE(files, out_file); writes out_file if given.
for i = 1:numel(files)
    S = load(files{i});
    if i == 1
        res = S.res;
        res.cases = {};
        res.done = {};
    end
    res.cases = [res.cases, S.res.cases];
    res.done = [res.done, S.res.done];
end
b = res.params;
C = bnd_cases(b);
names = cellfun(@(e) e.name, res.cases, 'UniformOutput', false);
[~, o] = ismember({C.name}, names);
res.cases = res.cases(o(o > 0));
res.key_idx = 1:numel(res.keys);
if nargin >= 2 && ~isempty(out_file)
    save(out_file, 'res', '-v7');
end
end
