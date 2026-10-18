function style_axes(ax, st)
%STYLE_AXES Recessive grid and axes.
set(ax, 'FontSize', st.font, 'Box', 'off', 'XGrid', 'on', 'YGrid', 'on', ...
    'GridColor', st.grid, 'TickDir', 'out');
end
