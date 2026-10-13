function fig_phase2(in_file, out_file)
%FIG_PHASE2 Phase 2 figure from results/phase2_proto2d.mat.
%   FIG_PHASE2() reads the default results file and writes results/fig_phase2.png:
%   top left, RMS TSE over the runs after t_loss, configuration 'main', each policy;
%   top right, the same for configuration 'sg_gate' (gyro scale factor 0.5%);
%   bottom left, RMS NSE (solid) and FTE (dashed), 'main';
%   bottom right, mean NEES of position and velocity with the chi^2 band, 'main'.
root = fileparts(fileparts(mfilename('fullpath')));
if nargin < 1 || isempty(in_file)
    in_file = fullfile(root, 'results', 'phase2_proto2d.mat');
end
if nargin < 2 || isempty(out_file)
    out_file = fullfile(root, 'results', 'fig_phase2.png');
end
S = load(in_file);
s = phase2_summary(S.res);
q = S.res.params.proto2d;
colors = struct('fixed', [42 120 214]/255, 'oneway', [235 104 52]/255, 'alternating', [27 175 122]/255);
after = s.t >= 0;
t = s.t(after);
cm = find(strcmp({s.config.name}, 'main'));
cs = find(strcmp({s.config.name}, 'sg_gate'));

fig = figure('Visible', 'off', 'Color', 'w', 'Position', [100 100 1100 760]);
panels = {cm, 'tse_rms', 'RMS TSE [m]', 'main: IMU errors drawn per run'; ...
          cs, 'tse_rms', 'RMS TSE [m]', sprintf('sg_gate: gyro scale factor %.1f%%', 100*q.gate.sg)};
for k = 1:2
    ax = subplot(2, 2, k);
    hold(ax, 'on');
    c = panels{k, 1};
    pol = s.config(c).policy;
    for j = 1:numel(pol)
        y = pol(j).(panels{k, 2});
        plot(ax, t, y(after), '-', 'Color', colors.(pol(j).name), 'LineWidth', 1.5);
    end
    xline_at(ax, q.t_gate);
    set(ax, 'Box', 'off', 'XGrid', 'on', 'YGrid', 'on');
    xlabel(ax, 'time after t_{loss} [s]');
    ylabel(ax, panels{k, 3});
    title(ax, panels{k, 4}, 'Interpreter', 'none');
    legend(ax, {pol.name}, 'Location', 'northwest', 'Box', 'off');
end

ax = subplot(2, 2, 3);
hold(ax, 'on');
pol = s.config(cm).policy;
for j = 1:numel(pol)
    plot(ax, t, pol(j).nse_rms(after), '-', 'Color', colors.(pol(j).name), 'LineWidth', 1.5);
    plot(ax, t, pol(j).fte_rms(after), '--', 'Color', colors.(pol(j).name), 'LineWidth', 1.0);
end
xline_at(ax, q.t_gate);
set(ax, 'Box', 'off', 'XGrid', 'on', 'YGrid', 'on');
xlabel(ax, 'time after t_{loss} [s]');
ylabel(ax, 'RMS NSE (solid), FTE (dashed) [m]');
title(ax, 'main: navigation and flight technical error');

ax = subplot(2, 2, 4);
hold(ax, 'on');
for j = 1:numel(pol)
    plot(ax, s.t, pol(j).anees, '-', 'Color', colors.(pol(j).name), 'LineWidth', 1.2);
end
plot(ax, s.t([1 end]), s.nees_band([1 1]), 'k:', s.t([1 end]), s.nees_band([2 2]), 'k:');
xline_at(ax, 0);
xline_at(ax, q.t_gate);
set(ax, 'Box', 'off', 'XGrid', 'on', 'YGrid', 'on', 'YScale', 'log');
xlabel(ax, 'time after t_{loss} [s]');
ylabel(ax, sprintf('mean NEES (p, v), N = %d', s.N));
title(ax, sprintf('main: NEES, %.0f%% band [%.2f, %.2f]', 100*q.gate.nees_conf, s.nees_band));
print(fig, out_file, '-dpng', '-r150');
close(fig);
end

function xline_at(ax, x)
% Vertical dotted line at x (xline is newer than some Octave versions).
yl = get(ax, 'YLim');
plot(ax, [x x], yl, 'k:', 'HandleVisibility', 'off');
set(ax, 'YLim', yl);
end
