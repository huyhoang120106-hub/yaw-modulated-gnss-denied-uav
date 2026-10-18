function files = plot_observability(obs, names, sweep, outdir)
%PLOT_OBSERVABILITY Covariance-analysis and yaw-modulation sweep figures.
%   obs    cell array of OBSERVABILITY_INFORMATION results, one per policy
%   names  policy names
%   sweep  struct from RUN_ALL with fields amp_deg, periods, sig_ba (amp x period),
%          lambda_hover (amp x 1)
%   Writes fig_covariance.png and fig_sweep.png.

st = plot_style();
ix = eskf_index();
files = {};

% --- sigma(t) along the figure-eight --------------------------------------------
fig = new_figure(1000, 800);
ax1 = subplot(2, 1, 1);
ax2 = subplot(2, 1, 2);
hold(ax1, 'on');
hold(ax2, 'on');
for i = 1:numel(obs)
    o = obs{i};
    sba = sqrt(mean(o.sigma_hist(ix.ba(1:2), :).^2, 1));
    sth = sqrt(mean(o.sigma_hist(ix.th(1:2), :).^2, 1))*180/pi;
    k = 1:4:numel(o.t);
    semilogy(ax1, o.t(k), sba(k), st.lines{i}, 'Color', st.colors(i, :), 'LineWidth', st.lw);
    semilogy(ax2, o.t(k), sth(k), st.lines{i}, 'Color', st.colors(i, :), 'LineWidth', st.lw);
end
set(ax1, 'YScale', 'log');
set(ax2, 'YScale', 'log');
style_axes(ax1, st);
style_axes(ax2, st);
ylabel(ax1, '\sigma b_a, horizontal [m/s^2]');
ylabel(ax2, '\sigma tilt [deg]');
xlabel(ax2, 'time [s]');
title(ax1, 'Covariance analysis: accelerometer bias (with process noise)', 'FontSize', st.font + 1);
title(ax2, 'Covariance analysis: roll/pitch', 'FontSize', st.font + 1);
legend(ax1, names, 'Location', 'eastoutside', 'Box', 'off');
legend(ax2, names, 'Location', 'eastoutside', 'Box', 'off');
files{end+1} = fullfile(outdir, 'fig_covariance.png');
save_figure(fig, files{end});

% --- Sweep over modulation amplitude and period ------------------------------------
fig = new_figure(1000, 800);
ax1 = subplot(2, 1, 1);
ax2 = subplot(2, 1, 2);
hold(ax1, 'on');
labels = cell(1, numel(sweep.periods));
for j = 1:numel(sweep.periods)
    semilogy(ax1, sweep.amp_deg, sweep.sig_ba(:, j), [st.lines{j} 'o'], 'Color', st.colors(j, :), ...
        'LineWidth', st.lw, 'MarkerSize', 5, 'MarkerFaceColor', st.colors(j, :));
    labels{j} = sprintf('period %g s', sweep.periods(j));
end
set(ax1, 'YScale', 'log');
style_axes(ax1, st);
ylabel(ax1, '\sigma b_a at 60 s [m/s^2]');
title(ax1, 'Figure-eight: bias uncertainty vs sinusoidal yaw amplitude', 'FontSize', st.font + 1);
legend(ax1, labels, 'Location', 'eastoutside', 'Box', 'off');

lam = max(sweep.lambda_hover, 0);
plot(ax2, sweep.amp_deg, lam, '-o', 'Color', st.colors(1, :), ...
    'LineWidth', st.lw, 'MarkerSize', 5, 'MarkerFaceColor', st.colors(1, :));
hold(ax2, 'on');
style_axes(ax2, st);
if lam(1) < 1e-6*max(lam)
    text(ax2, sweep.amp_deg(1), 0, '  0: b_a and wind not separable', 'VerticalAlignment', 'bottom', ...
        'FontSize', st.font, 'Color', [0.25 0.25 0.25]);
end
legend(ax2, {'hover'}, 'Location', 'eastoutside', 'Box', 'off');
xlabel(ax2, 'yaw modulation amplitude [deg]');
ylabel(ax2, '\lambda_{min} of normalised Gramian');
title(ax2, sprintf('Hover in wind: weakest observable direction (period %g s)', sweep.hover_period), ...
    'FontSize', st.font + 1);
files{end+1} = fullfile(outdir, 'fig_sweep.png');
save_figure(fig, files{end});
end
