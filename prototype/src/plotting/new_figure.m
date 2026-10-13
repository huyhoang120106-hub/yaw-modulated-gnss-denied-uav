function fig = new_figure(width, height)
%NEW_FIGURE Invisible white figure of the given size in pixels.
fig = figure('Visible', 'off', 'Color', 'w', 'Position', [100 100 width height]);
end
