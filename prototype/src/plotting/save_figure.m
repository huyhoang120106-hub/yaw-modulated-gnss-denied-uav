function save_figure(fig, path)
%SAVE_FIGURE Write a figure to PNG (works in MATLAB and in headless Octave).
print(fig, path, '-dpng', '-r150');
close(fig);
end
