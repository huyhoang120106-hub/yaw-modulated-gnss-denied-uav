function files = plot_results(runs, P, outdir)
%PLOT_RESULTS Figures of one closed-loop run per yaw policy.
%   files = PLOT_RESULTS(runs, P, outdir), runs a cell array of RUN_SCENARIO
%   outputs. Writes fig_paths.png, fig_yaw.png, fig_bias_wind.png and
%   fig_nav_error.png, and returns their paths.

st = plot_style();
n = numel(runs);
names = cellfun(@(r) r.name, runs, 'UniformOutput', false);
files = {};

% --- Horizontal paths: one panel per policy ------------------------------------
fig = new_figure(1000, 820);
for i = 1:n
    r = runs{i};
    ax = subplot(2, ceil(n/2), i);
    hold(ax, 'on');
    plot(ax, r.p_ref(1, :), r.p_ref(2, :), '-', 'Color', st.ref, 'LineWidth', 1);
    plot(ax, r.p(1, :), r.p(2, :), st.lines{1}, 'Color', st.colors(i, :), 'LineWidth', st.lw);
    plot(ax, r.p_hat(1, :), r.p_hat(2, :), ':', 'Color', 0.6*st.colors(i, :), 'LineWidth', 1);
    axis(ax, 'equal');
    style_axes(ax, st);
    title(ax, r.name, 'FontSize', st.font + 1);
    xlabel(ax, 'East [m]');
    ylabel(ax, 'North [m]');
    legend(ax, {'reference', 'true', 'estimated'}, 'Location', 'southoutside', ...
        'Orientation', 'horizontal', 'Box', 'off');
end
files{end+1} = fullfile(outdir, 'fig_paths.png');
save_figure(fig, files{end});

% --- Heading ------------------------------------------------------------------
fig = new_figure(1000, 420);
ax = axes(fig);
hold(ax, 'on');
for i = 1:n
    k = 1:10:numel(runs{i}.t);
    psi = runs{i}.eul(3, k)*180/pi;
    psi([false, abs(diff(psi)) > 180]) = NaN;   % break the line at +/-180 deg wraps
    plot(ax, runs{i}.t(k), psi, st.lines{i}, 'Color', st.colors(i, :), 'LineWidth', st.lw);
end
style_axes(ax, st);
xlabel(ax, 'time [s]');
ylabel(ax, 'heading [deg]');
title(ax, 'Heading flown by each yaw policy', 'FontSize', st.font + 1);
legend(ax, names, 'Location', 'eastoutside', 'Box', 'off');
files{end+1} = fullfile(outdir, 'fig_yaw.png');
save_figure(fig, files{end});

% --- Accelerometer bias and wind estimation errors ----------------------------------
fig = new_figure(1000, 800);
ax1 = subplot(2, 1, 1);
ax2 = subplot(2, 1, 2);
hold(ax1, 'on');
hold(ax2, 'on');
for i = 1:n
    r = runs{i};
    eba = sqrt(sum((r.ba_hat(1:2, :) - r.ba(1:2, :)).^2, 1));
    ew = sqrt(sum((r.w_hat - r.wind(1:2, :)).^2, 1));
    [ts, ys] = smooth_series(r.t, eba, 0.5, 0.1);
    plot(ax1, ts, ys, st.lines{i}, 'Color', st.colors(i, :), 'LineWidth', st.lw);
    [ts, ys] = smooth_series(r.t, ew, 1.0, 0.2);
    plot(ax2, ts, ys, st.lines{i}, 'Color', st.colors(i, :), 'LineWidth', st.lw);
end
style_axes(ax1, st);
style_axes(ax2, st);
ylabel(ax1, '|b_a error|, horizontal [m/s^2]');
ylabel(ax2, '|wind error|, horizontal [m/s]');
xlabel(ax2, 'time [s]');
title(ax1, 'Accelerometer-bias estimation error', 'FontSize', st.font + 1);
title(ax2, 'Wind estimation error (1 s moving average)', 'FontSize', st.font + 1);
legend(ax1, names, 'Location', 'eastoutside', 'Box', 'off');
legend(ax2, names, 'Location', 'eastoutside', 'Box', 'off');
shade_interval(ax1, P.flow.outage, st);
shade_interval(ax2, P.flow.outage, st);
files{end+1} = fullfile(outdir, 'fig_bias_wind.png');
save_figure(fig, files{end});

% --- Horizontal navigation error ---------------------------------------------
fig = new_figure(1000, 420);
ax = axes(fig);
hold(ax, 'on');
for i = 1:n
    r = runs{i};
    e = sqrt(sum((r.p_hat(1:2, :) - r.p(1:2, :)).^2, 1));
    k = 1:10:numel(r.t);
    plot(ax, r.t(k), e(k), st.lines{i}, 'Color', st.colors(i, :), 'LineWidth', st.lw);
end
style_axes(ax, st);
xlabel(ax, 'time [s]');
ylabel(ax, 'horizontal position error [m]');
title(ax, 'Navigation error without GNSS', 'FontSize', st.font + 1);
legend(ax, names, 'Location', 'eastoutside', 'Box', 'off');
shade_interval(ax, P.flow.outage, st);
files{end+1} = fullfile(outdir, 'fig_nav_error.png');
save_figure(fig, files{end});
end
