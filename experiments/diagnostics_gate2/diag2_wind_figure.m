function diag2_wind_figure(in_file, out_png)
%DIAG2_WIND_FIGURE Regime map of the wind non-stationarity sweep, from results/ only (CLAUDE.md rule 8).
%   DIAG2_WIND_FIGURE(in_file, out_png), in_file a DIAG2_WIND_SWEEP (or
%   DIAG2_WIND_MERGE) result; default results/diag2_wind.mat and
%   results/diag2_wind_regime.png.
%   Left: fixed / alternating TSE ratio at the Gate 2 time against the drift
%   rate r_eff of the wind, with the 95% bootstrap interval; ramp family (both
%   filter gust models) and OU cells; the line ratio = d.wind.ratio_req and
%   the analytic boundary r* = g dth_req (DIAG2_WIND_SUMMARY), median over the
%   cells with its range shaded. r = 0 is drawn at the left edge.
%   Right: OU cells in the sigma_u x tau plane, coloured by the same ratio,
%   with the curve r_eff(sigma, tau) = r* (left of it the analytic condition
%   allows the sweep to help).
root = fileparts(fileparts(fileparts(mfilename('fullpath'))));
if nargin < 1 || isempty(in_file)
    in_file = fullfile(root, 'results', 'diag2_wind.mat');
end
if nargin < 2 || isempty(out_png)
    out_png = fullfile(root, 'results', 'diag2_wind_regime.png');
end
S = load(in_file);
res = S.res;
d = res.diag;
s = diag2_wind_summary(res);
C = s.cell;
T = d.wind.T_eff;
req = d.wind.ratio_req;
rs = [C.r_star];
r_lo = min([C(~([C.r_eff] == 0)).r_eff, rs])/6;
x0 = r_lo;                                   % where r = 0 is drawn
xr = @(r) max(r, x0);
fig = figure('Visible', 'off', 'Color', 'w', 'Position', [100 100 1250 470]);

ax = subplot(1, 2, 1);
hold(ax, 'on');
xmax = 2*max([C.r_eff, rs]);
patch(ax, [min(rs), max(rs), max(rs), min(rs)], [0.2, 0.2, 3, 3], [0.9 0.9 0.9], 'EdgeColor', 'none');
plot(ax, median(rs)*[1 1], [0.2 3], '-', 'Color', [0.4 0.4 0.4], 'LineWidth', 1.2);
plot(ax, [x0/1.5, xmax], req*[1 1], 'k--', 'LineWidth', 1);
plot(ax, [x0/1.5, xmax], [1 1], ':', 'Color', [0.5 0.5 0.5]);
sty = {'ramp', 'truth', 'o-', [27 120 214]/255; 'ramp', 'phase2', 's--', [235 104 52]/255; 'ou', 'truth', '^', [27 155 102]/255};
h = zeros(1, size(sty, 1));
lab = {'ramp, filter: no gust model', 'ramp, filter: Phase 2 gust model', 'OU \sigma_u x \tau'};
for i = 1:size(sty, 1)
    sel = strcmp({C.family}, sty{i, 1}) & strcmp({C.filter}, sty{i, 2});
    if ~any(sel)
        continue;
    end
    cc = C(sel);
    [~, o] = sort([cc.r_eff]);
    cc = cc(o);
    x = xr([cc.r_eff]);
    y = [cc.ratio_gate];
    ci = reshape([cc.ci_gate], 2, []);
    he = errorbar(ax, x, y, y - ci(1, :), ci(2, :) - y, sty{i, 3});
    set(he, 'Color', sty{i, 4}, 'MarkerFaceColor', sty{i, 4}, 'LineWidth', 1.1);
    h(i) = plot(ax, x, y, sty{i, 3}, 'Color', sty{i, 4}, 'MarkerFaceColor', sty{i, 4}, 'LineWidth', 1.1);
end
xt = unique([x0, d.wind.ramp(d.wind.ramp > 0)]);
set(ax, 'XScale', 'log', 'Box', 'off', 'XGrid', 'on', 'YGrid', 'on', 'XTick', xt, ...
    'XTickLabel', [{'0'}, arrayfun(@(v) sprintf('%g', v), xt(2:end), 'UniformOutput', false)]);
light_grid(ax);
xlim(ax, [x0/1.5, xmax]);
ylim(ax, [0.2 3]);
xlabel(ax, 'wind drift rate r_{eff} [m/s^2]  (r = 0 at the left edge)');
ylabel(ax, sprintf('TSE ratio fixed / alternating at %g s', T));
title(ax, sprintf('D2 setup, N = %d; grey: r^* = g \\delta\\theta_{req}', s.N));
shown = h ~= 0;
legend(h(shown), lab(shown), 'Location', 'northeast');

ax = subplot(1, 2, 2);
hold(ax, 'on');
sel = strcmp({C.family}, 'ou');
cc = C(sel);
sg = [cc.sigma];
tau = [cc.tau];
y = [cc.ratio_gate];
tt = logspace(log10(min(tau)/1.5), log10(max(tau)*1.5), 100);
sstar = median(rs)*T./sqrt(2*(1 - exp(-T./tt)));
plot(ax, sstar, tt, '-', 'Color', [0.4 0.4 0.4], 'LineWidth', 1.5);
lim = 1 + 2*(req - 1)*[-1, 1];
% diverging map: red below 1 (the sweep hurts), white at 1, blue above;
% saturated at 1 +/- 2 (req - 1), so req sits half way to full blue
lo = [200 60 50]/255;
hi = [30 90 180]/255;
n2 = 32;
map = [lo + (1 - lo).*((0:n2-1)'/n2); 1 - (1 - hi).*((1:n2)'/n2)];
colormap(ax, map);
caxis(ax, lim);
for i = 1:numel(cc)
    u = min(max((y(i) - lim(1))/(lim(2) - lim(1)), 0), 1);
    col = map(1 + round(u*(size(map, 1) - 1)), :);
    plot(ax, sg(i), tau(i), 's', 'MarkerSize', 22, 'MarkerFaceColor', col, 'MarkerEdgeColor', [0.45 0.45 0.45]);
    text(ax, sg(i)*1.18, tau(i), sprintf('%.2f', y(i)), 'FontSize', 9);
end
cb = colorbar(ax);
ylabel(cb, sprintf('ratio at %g s', T));
set(ax, 'XScale', 'log', 'YScale', 'log', 'Box', 'off', 'XGrid', 'on', 'YGrid', 'on', ...
    'XTick', unique(sg), 'YTick', unique(tau), ...
    'XTickLabel', arrayfun(@(v) sprintf('%g', v), unique(sg), 'UniformOutput', false), ...
    'YTickLabel', arrayfun(@(v) sprintf('%g', v), unique(tau), 'UniformOutput', false));
light_grid(ax);
xlim(ax, [min(sg)/1.6, max(sg)*1.8]);
ylim(ax, [min(tau)/1.5, max(tau)*1.5]);
xlabel(ax, '\sigma_u [m/s]');
ylabel(ax, '\tau [s]');
title(ax, sprintf('OU cells; line: r_{eff}(\\sigma_u, \\tau) = r^* = %.3f m/s^2', median(rs)));
print(fig, out_png, '-dpng', '-r150');
close(fig);
fprintf('Wrote %s\n', out_png);
end

function light_grid(ax)
% Light grid lines (the Octave default draws them black).
try
    set(ax, 'GridColor', [0.85 0.85 0.85], 'MinorGridColor', [0.92 0.92 0.92], 'XMinorGrid', 'off', 'YMinorGrid', 'off');
catch
end
end
