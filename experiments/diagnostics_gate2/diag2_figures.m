function diag2_figures(in_file, out_dir)
%DIAG2_FIGURES Figures of the Gate 2 diagnostics from a DIAG2_MONTE_CARLO file.
%   DIAG2_FIGURES(in_file, out_dir) writes, from results/ only (CLAUDE.md rule 8):
%   diag2_fig1_tse.png   RMS TSE after t_loss, fixed yaw (left) and alternating (right), D0-D4
%   diag2_fig2_tilt.png  RMS tilt error, D0, D1, D4a, D4b alternating, D0 fixed dashed
%   diag2_fig3_nees.png  mean NEES of p, v with the chi^2 95% band, D0 and D3, both policies
root = fileparts(fileparts(fileparts(mfilename('fullpath'))));
if nargin < 1 || isempty(in_file)
    in_file = fullfile(root, 'results', 'diag2.mat');
end
if nargin < 2 || isempty(out_dir)
    out_dir = fullfile(root, 'results');
end
S = load(in_file);
res = S.res;
t_loss = res.params.outage.t_loss;
N = numel(res.seeds);
band = 2*[gammaincinv(0.025, 4*N/2), gammaincinv(0.975, 4*N/2)]/N;
col = struct('D0', [0 0 0], 'D1', [42 120 214]/255, 'D2', [27 175 122]/255, ...
    'D3', [235 104 52]/255, 'D4a', [150 90 200]/255, 'D4b', [200 160 40]/255);
names = {res.config.name};

fig = figure('Visible', 'off', 'Color', 'w', 'Position', [100 100 1100 420]);
for k = 1:2
    ax = subplot(1, 2, k);
    hold(ax, 'on');
    pol = {'fixed', 'alternating'};
    shown = {};
    for c = 1:numel(names)
        j = find(strcmp(res.config(c).policies, pol{k}));
        if isempty(j)
            continue;
        end
        R = res.config(c).runs{j};
        t = R(1).t - t_loss;
        y = sqrt(mean(cat(1, R.tse).^2, 1));
        a = t >= 0;
        plot(ax, t(a), y(a), '-', 'Color', col.(names{c}), 'LineWidth', 1.4);
        shown{end+1} = names{c}; %#ok<AGROW>
    end
    set(ax, 'Box', 'off', 'XGrid', 'on', 'YGrid', 'on');
    xlabel(ax, 'time after t_{loss} [s]');
    ylabel(ax, 'RMS TSE [m]');
    title(ax, sprintf('%s yaw after t_{loss}, N = %d', pol{k}, N));
    legend(ax, shown, 'Location', 'northwest', 'Box', 'off');
end
print(fig, fullfile(out_dir, 'diag2_fig1_tse.png'), '-dpng', '-r150');
close(fig);

fig = figure('Visible', 'off', 'Color', 'w', 'Position', [100 100 760 440]);
ax = axes(fig);
hold(ax, 'on');
shown = {};
for nm = {'D0', 'D1', 'D4a', 'D4b'}
    c = find(strcmp(names, nm{1}));
    R = res.config(c).runs{strcmp(res.config(c).policies, 'alternating')};
    t = R(1).t - t_loss;
    plot(ax, t, 1e3*sqrt(mean(cat(1, R.tilt_err).^2, 1)), '-', 'Color', col.(nm{1}), 'LineWidth', 1.3);
    shown{end+1} = sprintf('%s alternating, Psi = %.0f deg', nm{1}, 180/pi*res.diag.cases(c).amp); %#ok<AGROW>
end
c = find(strcmp(names, 'D0'));
R = res.config(c).runs{strcmp(res.config(c).policies, 'fixed')};
plot(ax, R(1).t - t_loss, 1e3*sqrt(mean(cat(1, R.tilt_err).^2, 1)), '--', 'Color', col.D0, 'LineWidth', 1.1);
shown{end+1} = 'D0 fixed';
set(ax, 'Box', 'off', 'XGrid', 'on', 'YGrid', 'on');
xlabel(ax, 'time after t_{loss} [s]');
ylabel(ax, 'RMS tilt error |theta_{hat} - theta| [mrad]');
title(ax, sprintf('Tilt error, N = %d', N));
legend(ax, shown, 'Location', 'northwest', 'Box', 'off');
print(fig, fullfile(out_dir, 'diag2_fig2_tilt.png'), '-dpng', '-r150');
close(fig);

fig = figure('Visible', 'off', 'Color', 'w', 'Position', [100 100 760 440]);
ax = axes(fig);
hold(ax, 'on');
shown = {};
styles = {'--', '-'};
for nm = {'D0', 'D3'}
    c = find(strcmp(names, nm{1}));
    for j = 1:2
        pol = res.config(c).policies{j};
        R = res.config(c).runs{j};
        t = R(1).t - t_loss;
        plot(ax, t, mean(cat(1, R.nees), 1), styles{1 + strcmp(pol, 'alternating')}, ...
            'Color', col.(nm{1}), 'LineWidth', 1.2);
        shown{end+1} = sprintf('%s %s', nm{1}, pol); %#ok<AGROW>
    end
end
plot(ax, t([1 end]), band([1 1]), 'k:', t([1 end]), band([2 2]), 'k:', 'HandleVisibility', 'off');
set(ax, 'Box', 'off', 'XGrid', 'on', 'YGrid', 'on', 'YScale', 'log');
xlabel(ax, 'time after t_{loss} [s]');
ylabel(ax, sprintf('mean NEES (p, v), N = %d', N));
title(ax, sprintf('NEES, 95%% band [%.2f, %.2f]', band));
legend(ax, shown, 'Location', 'northwest', 'Box', 'off');
print(fig, fullfile(out_dir, 'diag2_fig3_nees.png'), '-dpng', '-r150');
close(fig);
end
