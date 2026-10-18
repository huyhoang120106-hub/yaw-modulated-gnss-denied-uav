function res = wp1b_merge(files, out_file)
%WP1B_MERGE Merge WP1B_RUN parts (cell array of files) into one result, in trajectory order.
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
[~, o] = sort(cellfun(@(n) find(strcmp({res.traj.name}, n)), {res.rows.traj}));
res.rows = res.rows(o);
if nargin >= 2 && ~isempty(out_file)
    save(out_file, 'res', '-v7');
end
end
