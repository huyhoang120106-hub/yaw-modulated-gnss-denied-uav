function res = bnd_run_all(p, out_file)
%BND_RUN_ALL Whole WP1 run in one process: BND_RUN on every trajectory, BND_RUN_D, tables, figure.
%   res = BND_RUN_ALL(p, out_file), default results/break_null_direction.mat;
%   writes results/break_null_direction_tables.md and results/fig_bnd_excitation.png.
%   About 30 min in Octave on one core (16 trajectories; the hover trajectory
%   carries 14 cases). To split it, run BND_RUN(p, part_file, key_idx) in
%   several processes, BND_MERGE the parts, then BND_RUN_D, BND_BUDGET, BND_TABLES and
%   FIG_BND_EXCITATION as below.
root = fileparts(fileparts(mfilename('fullpath')));
if nargin < 2 || isempty(out_file)
    out_file = fullfile(root, 'results', 'break_null_direction.mat');
end
part = [out_file(1:end - 4), '_part.mat'];
bnd_run(p, part);
bnd_merge({part}, out_file);
bnd_run_d(p, out_file, out_file);
res = bnd_budget(p, out_file, out_file);
bnd_tables(res, fullfile(root, 'results', 'break_null_direction_tables.md'));
fig_bnd_excitation(out_file, fullfile(root, 'results', 'fig_bnd_excitation.png'));
end
