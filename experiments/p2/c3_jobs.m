function c3_jobs(part, nparts)
%C3_JOBS Stage C3 (analysis/staged/err/C3_criteria.md): S1 hover re-entry with the wind oracle split
%   into its mean (O1m) and gust (O1g) parts, plus O1 / O2 / O3, on C1's dev seeds 92101-92140, both
%   classes; worker part of nparts. Files results/p2/c3dev_std_<class>_<seed>.mat.
seeds = 92101:92140;
cfg = struct('W', [20 50], 'T_cal', 40, 'return_mode', 'none', 'T_settle', 10, ...
    'strategies', {{'S1'}}, 'oracles', true, 'oracle_split', true);   % as C1
J = {};
for cls = {'light', 'moderate'}
    for sd = seeds
        J{end + 1} = {cls{1}, sd}; %#ok<AGROW>
    end
end
for j = part:nparts:numel(J)
    p2_run(1, 1, 'c3dev_std', J{j}{1}, J{j}{2}, cfg);
end
end
