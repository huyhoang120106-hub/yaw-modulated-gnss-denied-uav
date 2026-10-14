function fig_bnd_excitation(in_file, out_file)
%FIG_BND_EXCITATION WP1 figure from results/break_null_direction.mat (CLAUDE.md rule 8).
%   FIG_BND_EXCITATION(in_file, out_file), defaults results/break_null_direction.mat
%   and results/fig_bnd_excitation.png.
%   Left: tilt CRB (larger principal std at t_loss + 60 s, decision wind rate)
%   against the excitation index of the trajectory (BND_GRAMIAN), one marker
%   per case: colour by group (A manoeuvres and sensors, B trajectories,
%   C wind prediction, D combinations, E out-and-back), open markers =
%   infeasible; the STRONG and USEFUL limits as dashed lines.
%   Right: the larger principal tilt std after t_loss for a few cases.
root = fileparts(fileparts(mfilename('fullpath')));
if nargin < 1 || isempty(in_file)
    in_file = fullfile(root, 'results', 'break_null_direction.mat');
end
if nargin < 2 || isempty(out_file)
    out_file = fullfile(root, 'results', 'fig_bnd_excitation.png');
end
S = load(in_file);
res = S.res;
b = res.params;
E = res.cases;
if isfield(res, 'd_cases')
    E = [E, res.d_cases];
end
grp = {'A', 'B', 'C', 'D', 'E'};
col = [42 120 214; 235 104 52; 27 155 102; 150 60 170; 120 120 120]/255;
mk = {'o', 's', '^', 'd', 'v'};
fig = figure('Visible', 'off', 'Color', 'w', 'Position', [100 100 1250 480]);

ax = subplot(1, 2, 1);
hold(ax, 'on');
x = cellfun(@(e) e.G.index, E);
y = cellfun(@(e) 1e3*metric(e, b), E);
xl = [min(x) - 0.2, max(x) + 0.6];
plot(ax, xl, 1e3*b.class.strong*[1 1], 'k--');
plot(ax, xl, 1e3*b.class.useful*[1 1], '--', 'Color', [0.5 0.5 0.5]);
label = {'A0', 'M1', 'M2-30', 'M2-60', 'M3-20', 'M4-M3-20', 'W2-0.2', 'W2-1', 'B-circle-nose', ...
    'B-aggressive-fixed', 'B-straight-nose', 'E-outback-nose', 'D2-0.5deg', res.best.name};
h = zeros(1, numel(grp));
for g = 1:numel(grp)
    h(g) = plot(ax, NaN, NaN, mk{g}, 'Color', col(g, :), 'MarkerFaceColor', col(g, :), 'MarkerSize', 7);
    sel = find(cellfun(@(e) strcmp(e.case.group, grp{g}), E));
    for i = sel
        fc = col(g, :);
        if ~E{i}.feas.ok
            fc = 'w';
        end
        plot(ax, x(i), y(i), mk{g}, 'Color', col(g, :), 'MarkerFaceColor', fc, 'MarkerSize', 7, 'LineWidth', 1.2);
        if any(strcmp(label, E{i}.name))
            text(ax, x(i) + 0.05, y(i)*1.025, E{i}.name, 'FontSize', 8, 'Color', [0.25 0.25 0.25]);
        end
    end
end
set(ax, 'YScale', 'log', 'Box', 'off', 'XGrid', 'on', 'YGrid', 'on', 'YTick', [1 2 3 5 10], ...
    'YTickLabel', {'1', '2', '3', '5', '10'});
light_grid(ax);
xlim(ax, xl);
ylim(ax, [1.5 12]);
xlabel(ax, 'excitation index log_{10}(\sigma_{0}^2/\sigma_{reg}^2) of the outage window');
ylabel(ax, sprintf('tilt CRB at t_{loss} + %g s, larger axis [mrad]', b.T_metric));
title(ax, sprintf('dw/dt = %g m/s^2, \\tau_{wd} = %g s; open = infeasible; dashed: 3 / 10 mrad', ...
    b.dwdt_decision, b.tau_wd));
lab = {'A manoeuvres, sensors', 'B trajectories', 'C wind prediction', 'D combinations', 'E out-and-back'};
legend(h, lab, 'Location', 'southwest');

ax = subplot(1, 2, 2);
hold(ax, 'on');
want = {'A0', 'M2-60', 'W1', 'W2-0.2', res.best.name, 'B-aggressive-fixed'};
names = cellfun(@(e) e.name, E, 'UniformOutput', false);
cc = [42 120 214; 235 104 52; 160 160 160; 27 155 102; 150 60 170; 200 150 40]/255;
hl = [];
ll = {};
for j = 1:numel(want)
    i = find(strcmp(names, want{j}), 1);
    if isempty(i)
        continue;
    end
    s = E{i}.series;
    hl(end+1) = plot(ax, s.t, 1e3*s.tilt_max, '-', 'Color', cc(j, :), 'LineWidth', 1.8); %#ok<AGROW>
    ll{end+1} = want{j}; %#ok<AGROW>
end
plot(ax, [0 b.T_end], 1e3*b.class.strong*[1 1], 'k--');
plot(ax, [0 b.T_end], 1e3*b.class.useful*[1 1], '--', 'Color', [0.5 0.5 0.5]);
plot(ax, b.T_metric*[1 1], [1 20], ':', 'Color', [0.4 0.4 0.4]);
set(ax, 'YScale', 'log', 'Box', 'off', 'XGrid', 'on', 'YGrid', 'on', 'YTick', [1 2 3 5 10], ...
    'YTickLabel', {'1', '2', '3', '5', '10'});
light_grid(ax);
xlim(ax, [0 b.T_end]);
ylim(ax, [1.5 12]);
xlabel(ax, 'time after t_{loss} [s]');
ylabel(ax, 'tilt CRB, larger axis [mrad]');
title(ax, 'posterior CRB after the GNSS loss');
legend(hl, ll, 'Location', 'southeast', 'Interpreter', 'none');
print(fig, out_file, '-dpng', '-r150');
close(fig);
fprintf('Wrote %s\n', out_file);
end

function y = metric(e, b)
s = bnd_var(e, b.dwdt_decision, b.tau_wd);
y = s.metric(1);
end

function light_grid(ax)
% Light grid lines (the Octave default draws them black).
try
    set(ax, 'GridColor', [0.85 0.85 0.85], 'MinorGridColor', [0.92 0.92 0.92], 'XMinorGrid', 'off', 'YMinorGrid', 'off');
catch
end
end
