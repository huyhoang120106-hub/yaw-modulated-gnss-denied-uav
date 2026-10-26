function fig_wps_policies(in_file, out_file)
%FIG_WPS_POLICIES WP-S Part A figure from results/wps_A_summary.mat (WPS_RUN_ALL).
%   FIG_WPS_POLICIES() writes results/fig_wps_policies.png: per IMU level, the
%   median error at 120 s after t_loss of every policy for E0 and A1, with the
%   bootstrap 95% CI as error bars; the E0-fixed-heading level (E0 under P0) as a
%   dashed line.
root = fileparts(fileparts(mfilename('fullpath')));
if nargin < 1 || isempty(in_file)
    in_file = fullfile(root, 'results', 'wps_A_summary.mat');
end
if nargin < 2 || isempty(out_file)
    out_file = fullfile(root, 'results', 'fig_wps_policies.png');
end
S = load(in_file);
R = S.R;
nl = numel(R.lv);
colors = {[235 104 52]/255, [42 120 214]/255};
est = {'E0', 'A1'};
fig = figure('Visible', 'off', 'Color', 'w', 'Position', [100 100 1000 420]);
for l = 1:nl
    g = R.lv(l);
    ax = subplot(1, nl, l);
    hold(ax, 'on');
    np = numel(g.names);
    x = 1:np;
    h = zeros(1, 2);
    for k = 1:2
        m = g.med.(est{k})(:, end).';
        ci = squeeze(g.med_ci.(est{k})(:, :, end));
        xo = x + (k - 1.5)*0.2;
        he = errorbar(ax, xo, m, m - ci(1, :), ci(2, :) - m);
        set(he, 'Color', colors{k}, 'LineStyle', 'none', 'LineWidth', 1);
        h(k) = plot(ax, xo, m, 'o', 'Color', colors{k}, 'MarkerFaceColor', colors{k}, 'MarkerSize', 6);
    end
    y0 = g.med.E0(strcmp(g.names, 'P0'), end);
    plot(ax, [0.5, np + 0.5], [y0 y0], '--', 'Color', [0.4 0.4 0.4]);
    set(ax, 'XTick', x, 'XTickLabel', strrep(g.names, '_', ' '), 'Box', 'off', 'YGrid', 'on', 'XLim', [0.5, np + 0.5]);
    ylabel(ax, 'median error 120 s after t_{loss} [m]');
    title(ax, sprintf('%s, \\sigma_u = %.1f m/s, %d seeds, random t_{loss}', g.level, R.sigma, g.N));
    if l == 1
        legend(ax, h, est, 'Location', 'northeast', 'Box', 'off');
    end
end
print(fig, out_file, '-dpng', '-r150');
close(fig);
end
