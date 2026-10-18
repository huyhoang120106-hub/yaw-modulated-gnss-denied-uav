function cells = diag2_wind_cells(p, d)
%DIAG2_WIND_CELLS Cells of the wind non-stationarity sweep (logged only, no gate decision).
%   cells = DIAG2_WIND_CELLS(p, d), d = DIAG2_PARAMS(p). Each cell is the case
%   d.wind.base (D2) with a field wind = struct(sigma, tau, ramp, filter_gust)
%   for DIAG2_RUN, in this order:
%     ramp family, filter 'truth'    one cell per d.wind.ramp
%     OU family                      d.wind.ou_sigma x d.wind.ou_tau
%     ramp family, filter 'phase2'   one cell per d.wind.ramp
%   Extra fields: family ('ramp' | 'ou'), filter ('truth' | 'phase2'), and
%   r_eff [m/s^2], the drift rate of the wind over d.wind.T_eff: the ramp
%   itself, or for an OU wind the standard deviation of its change over T
%   divided by T, sigma sqrt(2 (1 - exp(-T/tau)))/T (per axis).
base = d.cases(strcmp({d.cases.name}, d.wind.base));
T = d.wind.T_eff;
cells = struct([]);
for ftype = d.wind.ramp_filters
    if strcmp(ftype{1}, 'truth')
        fg = [];
    else
        fg = [p.proto2d.gust.sigma, p.proto2d.gust.tau];
    end
    for r = d.wind.ramp
        c = base;
        c.name = sprintf('ramp %.3g (%s)', r, ftype{1});
        c.desc = sprintf('D2, no gusts, ramp %.3g m/s^2, filter gust model: %s', r, ftype{1});
        c.wind = struct('sigma', 0, 'tau', d.wind.ramp_tau, 'ramp', r, 'filter_gust', fg);
        c.family = 'ramp';
        c.filter = ftype{1};
        c.r_eff = r;
        cells = add(cells, c);
    end
    if strcmp(ftype{1}, 'truth')
        for tau = d.wind.ou_tau
            for sg = d.wind.ou_sigma
                c = base;
                c.name = sprintf('OU %.2g/%g', sg, tau);
                c.desc = sprintf('D2, OU gust sigma %.2g m/s, tau %g s', sg, tau);
                c.wind = struct('sigma', sg, 'tau', tau, 'ramp', 0, 'filter_gust', []);
                c.family = 'ou';
                c.filter = 'truth';
                c.r_eff = sg*sqrt(2*(1 - exp(-T/tau)))/T;
                cells = add(cells, c);
            end
        end
    end
end
end

function cells = add(cells, c)
if isempty(cells)
    cells = c;
else
    cells(end+1) = c;
end
end
