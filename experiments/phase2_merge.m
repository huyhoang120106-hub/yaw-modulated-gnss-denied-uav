function res = phase2_merge(files, out_file)
%PHASE2_MERGE Join PHASE2_MONTE_CARLO results run over disjoint seed sets.
%   res = PHASE2_MERGE(files, out_file), files a cell array of .mat files
%   with the same configurations and policies (for example one per process);
%   seeds are joined in file order. Saves res to out_file when given.
for f = 1:numel(files)
    S = load(files{f});
    if f == 1
        res = S.res;
        continue;
    end
    res.seeds = [res.seeds, S.res.seeds];
    for c = 1:numel(res.config)
        if ~strcmp(res.config(c).name, S.res.config(c).name) || ...
                ~isequal(res.config(c).policies, S.res.config(c).policies)
            error('phase2_merge:layout', 'File %s has other configurations.', files{f});
        end
        for j = 1:numel(res.config(c).runs)
            res.config(c).runs{j} = [res.config(c).runs{j}, S.res.config(c).runs{j}];
        end
    end
end
if numel(unique(res.seeds)) ~= numel(res.seeds)
    error('phase2_merge:seeds', 'A seed appears twice.');
end
if nargin > 1 && ~isempty(out_file)
    save(out_file, 'res', '-v7');
    fprintf('Saved %s\n', out_file);
end
end
