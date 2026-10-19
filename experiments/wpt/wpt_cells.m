function cells = wpt_cells(levels, sigma_u, extra_level, extra_sigma)
%WPT_CELLS The WP-T cells: every level x every sigma_u, then one extra cell.
%   cells = WPT_CELLS(levels, sigma_u, extra_level, extra_sigma), struct array with
%   fields level, sigma [m/s] and name ('<level>_su<100 sigma>', e.g. 'G1_su150').
cells = struct('level', {}, 'sigma', {}, 'name', {});
for i = 1:numel(levels)
    for j = 1:numel(sigma_u)
        cells(end + 1) = struct('level', levels{i}, 'sigma', sigma_u(j), ...
            'name', sprintf('%s_su%03d', levels{i}, round(100*sigma_u(j)))); %#ok<AGROW>
    end
end
cells(end + 1) = struct('level', extra_level, 'sigma', extra_sigma, ...
    'name', sprintf('%s_su%03d', extra_level, round(100*extra_sigma)));
end
