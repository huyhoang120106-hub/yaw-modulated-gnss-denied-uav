function fig_wpt_tsafe(in_file, out_file, method)
%FIG_WPT_TSAFE WP-T figure from results/wpt_summary.mat (WPT_RUN_ALL).
%   FIG_WPT_TSAFE() writes results/fig_wpt_tsafe.png: T_safe(50 m) of H1 + k(t)
%   against the gust sigma_u, one line per IMU level (G1, G0): median over the fresh
%   seeds with the IQR (25th / 75th percentiles) as error bars; the G2 cell
%   (sigma_u 1.5 m/s) as one extra point. Cells with a recalibrated k(t) use it
%   and are circled. method (optional, default 'H1') names the method in the title.
root = fileparts(fileparts(mfilename('fullpath')));
if nargin < 1 || isempty(in_file)
    in_file = fullfile(root, 'results', 'wpt_summary.mat');
end
if nargin < 2 || isempty(out_file)
    out_file = fullfile(root, 'results', 'fig_wpt_tsafe.png');
end
if nargin < 3 || isempty(method)
    method = 'H1';
end
S = load(in_file);
T = S.T;
width = 50;
levels = {'G1', 'G0', 'G2'};
colors = {[42 120 214]/255, [235 104 52]/255, [27 175 122]/255};
marks = {'o-', 's-', 'd'};
fig = figure('Visible', 'off', 'Color', 'w', 'Position', [100 100 640 440]);
ax = axes(fig);
hold(ax, 'on');
h = zeros(1, numel(levels));
lab = {};
for j = 1:numel(levels)
    r = T(strcmp({T.level}, levels{j}));
    if isempty(r)
        continue;
    end
    [sg, o] = sort([r.sigma]);
    r = r(o);
    med = zeros(size(sg));
    lo = zeros(size(sg));
    hi = zeros(size(sg));
    for i = 1:numel(r)
        q = r(i).S.tsafe([r(i).S.tsafe.w] == width);
        med(i) = q.med;
        lo(i) = q.p25;
        hi(i) = q.p75;
    end
    he = errorbar(ax, sg, med, med - lo, hi - med);
    set(he, 'Color', colors{j}, 'LineStyle', 'none', 'LineWidth', 1);
    h(j) = plot(ax, sg, med, marks{j}, 'Color', colors{j}, 'MarkerFaceColor', colors{j}, 'LineWidth', 1.5, 'MarkerSize', 7);
    rc = [r.recal];
    if any(rc)
        plot(ax, sg(rc), med(rc), 'ko', 'MarkerSize', 13, 'LineWidth', 1);
    end
    lab{end + 1} = levels{j}; %#ok<AGROW>
end
set(ax, 'Box', 'off', 'XGrid', 'on', 'YGrid', 'on');
xlabel(ax, '\sigma_u [m/s]');
ylabel(ax, sprintf('T_{safe}(%g m) [s] after t_{loss}', width));
title(ax, sprintf('%s + k(t): T_{safe}(%g m), median and IQR, %d fresh seeds per cell', method, width, T(1).S.nf));
legend(ax, h(h ~= 0), lab, 'Location', 'northeast', 'Box', 'off');
print(fig, out_file, '-dpng', '-r150');
close(fig);
end
