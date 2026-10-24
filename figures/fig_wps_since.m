function fig_wps_since(in_file, out_file)
%FIG_WPS_SINCE WP-S Part A figure from results/wps_A_summary.mat (WPS_RUN_ALL).
%   FIG_WPS_SINCE() writes results/fig_wps_since.png: per IMU level, the per-seed
%   ratio of A1's error at 120 s after t_loss under P2 to that under P1 (same seed)
%   against the time since the last pre-loss sweep, one marker per P2 period T
%   (seeds without a sweep before the loss left out); log ratio axis.
root = fileparts(fileparts(mfilename('fullpath')));
if nargin < 1 || isempty(in_file)
    in_file = fullfile(root, 'results', 'wps_A_summary.mat');
end
if nargin < 2 || isempty(out_file)
    out_file = fullfile(root, 'results', 'fig_wps_since.png');
end
S = load(in_file);
R = S.R;
nl = numel(R.lv);
colors = {[42 120 214]/255, [235 104 52]/255, [27 175 122]/255};
marks = {'o', 's', 'd'};
fig = figure('Visible', 'off', 'Color', 'w', 'Position', [100 100 1000 420]);
for l = 1:nl
    q = R.lv(l).since.pairs;
    Ts = unique(q.T).';
    ax = subplot(1, nl, l);
    hold(ax, 'on');
    h = zeros(1, numel(Ts));
    for k = 1:numel(Ts)
        in = q.T == Ts(k) & ~isnan(q.s);
        h(k) = plot(ax, q.s(in), q.ratio_A1(in), marks{k}, 'Color', colors{k}, 'MarkerSize', 4);
    end
    plot(ax, [0 300], [1 1], 'k--');
    set(ax, 'YScale', 'log', 'Box', 'off', 'XGrid', 'on', 'YGrid', 'on', 'XLim', [0 300]);
    xlabel(ax, 'time since the last sweep at t_{loss} [s]');
    ylabel(ax, 'A1 error at 120 s: P2 / P1 (same seed)');
    title(ax, R.lv(l).level);
    legend(ax, h, arrayfun(@(T) sprintf('P2, T = %d s', T), Ts, 'UniformOutput', false), 'Location', 'northeast', 'Box', 'off');
end
print(fig, out_file, '-dpng', '-r150');
close(fig);
end
