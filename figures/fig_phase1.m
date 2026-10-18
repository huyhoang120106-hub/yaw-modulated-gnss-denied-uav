function fig_phase1(in_file, out_file)
%FIG_PHASE1 Phase 1 figure from results/phase1_observability.mat.
%   FIG_PHASE1() reads the default results file and writes results/fig_phase1.png,
%   one column per drag model:
%   top, singular values of the observability matrix for cases (a)-(c);
%   bottom, eigenvalues of the empirical Gramian, fixed yaw vs the sweep.
root = fileparts(fileparts(mfilename('fullpath')));
if nargin < 1 || isempty(in_file)
    in_file = fullfile(root, 'results', 'phase1_observability.mat');
end
if nargin < 2 || isempty(out_file)
    out_file = fullfile(root, 'results', 'fig_phase1.png');
end
S = load(in_file);
res = S.res;
colors = [42 120 214; 235 104 52; 27 175 122]/255;
markers = {'o', 's', '^'};
nd = numel(res.drag);

fig = figure('Visible', 'off', 'Color', 'w', 'Position', [100 100 520*nd 760]);
for k = 1:nd
    v = res.drag(k);
    ax = subplot(2, nd, k);
    hold(ax, 'on');
    labels = cell(1, numel(v.cases));
    for i = 1:numel(v.cases)
        sv = v.cases(i).sv/v.cases(i).sv(1);
        sv = max(sv, 1e-18);
        semilogy(ax, 1:numel(sv), sv, ['-' markers{i}], 'Color', colors(i, :), ...
            'MarkerFaceColor', colors(i, :), 'MarkerSize', 5, 'LineWidth', 1.2);
        labels{i} = sprintf('%s: rank %d', v.cases(i).name, v.cases(i).rank);
    end
    set(ax, 'YScale', 'log', 'Box', 'off', 'XGrid', 'on', 'YGrid', 'on');
    xlabel(ax, 'index');
    ylabel(ax, 'O at hover: singular value / largest');
    title(ax, v.name, 'Interpreter', 'none');
    legend(ax, labels, 'Location', 'southwest', 'Box', 'off', 'Interpreter', 'none');

    ax = subplot(2, nd, nd + k);
    hold(ax, 'on');
    ef = v.gramian_fixed.summary.eig;
    es = v.gramian_sweep.summary.eig;
    semilogy(ax, 1:numel(ef), max(ef/ef(end), 1e-18), '-o', 'Color', colors(1, :), ...
        'MarkerFaceColor', colors(1, :), 'MarkerSize', 5, 'LineWidth', 1.2);
    semilogy(ax, 1:numel(es), max(es/es(end), 1e-18), '-s', 'Color', colors(2, :), ...
        'MarkerFaceColor', colors(2, :), 'MarkerSize', 5, 'LineWidth', 1.2);
    set(ax, 'YScale', 'log', 'Box', 'off', 'XGrid', 'on', 'YGrid', 'on');
    xlabel(ax, 'index (ascending)');
    ylabel(ax, 'Gramian: eigenvalue / largest');
    title(ax, v.name, 'Interpreter', 'none');
    legend(ax, {sprintf('fixed yaw: %d unobservable', v.gramian_fixed.summary.null_dim), ...
        sprintf('sweep: %d unobservable', v.gramian_sweep.summary.null_dim)}, ...
        'Location', 'southeast', 'Box', 'off', 'Interpreter', 'none');
end
print(fig, out_file, '-dpng', '-r150');
close(fig);
end
