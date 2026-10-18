function res = wp1bs_merge(files, out_file)
%WP1BS_MERGE Merge WP1BS_RUN parts (cell array of files) into one result, in unit order.
for i = 1:numel(files)
    S = load(files{i});
    if i == 1
        res = S.res;
        res.rows = S.res.rows([]);
        res.done = {};
    end
    res.rows = [res.rows, S.res.rows];
    res.done = [res.done, S.res.done];
end
names = cellfun(@(pl, tr) [pl, '-', tr], {res.rows.plat}, {res.rows.traj}, 'UniformOutput', false);
[~, o] = sort(cellfun(@(n) find(strcmp({res.units.name}, n)), names));
res.rows = res.rows(o);
if nargin >= 2 && ~isempty(out_file)
    save(out_file, 'res', '-v7');
end
end
