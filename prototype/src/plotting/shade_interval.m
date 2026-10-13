function shade_interval(ax, interval, st)
%SHADE_INTERVAL Grey band over a time interval (e.g. the optical-flow outage).
if isempty(interval)
    return;
end
yl = get(ax, 'YLim');
h = patch(ax, [interval(1) interval(2) interval(2) interval(1)], ...
    [yl(1) yl(1) yl(2) yl(2)], st.shade, 'EdgeColor', 'none');
uistack_bottom(ax, h);
set(ax, 'YLim', yl);
text(ax, mean(interval), yl(2), 'no optical flow', 'HorizontalAlignment', 'center', ...
    'VerticalAlignment', 'top', 'FontSize', st.font - 1, 'Color', [0.35 0.35 0.35]);
end

function uistack_bottom(ax, h)
ch = get(ax, 'Children');
set(ax, 'Children', [ch(ch ~= h); h]);
end
