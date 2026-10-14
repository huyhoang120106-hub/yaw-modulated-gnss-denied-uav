function s = diag2_wind_summary(res, out_md)
%DIAG2_WIND_SUMMARY Metrics of the wind non-stationarity sweep (DIAG2_WIND_SWEEP result).
%   s = DIAG2_WIND_SUMMARY(res, out_md) prints one table (cells x metrics) and,
%   if out_md is given, writes it as Markdown. Logged only: no gate decision.
%   Per cell (times after t_loss):
%     tse_fix, tse_alt  RMS TSE at d.t_report [m]
%     ratio             tse_fix./tse_alt (Gate 2 definition)
%     ci                95% interval of ratio at each d.t_report, paired
%                       bootstrap over the seeds (d.boot_n, d.boot_seed), 2 x n
%     tilt_rms          tilt error after t_loss, RMS over runs of the per-run
%                       time RMS [rad], [fixed, alternating]
%     tilt_tloss        RMS tilt error at t_loss [rad] (both policies share the
%                       time before t_loss)
%     nees_after        fraction of log samples in (0, t_gate] with the mean
%                       NEES of p, v inside the chi^2 95% band, [fixed, alt]
%     r_eff             drift rate of the wind (DIAG2_WIND_CELLS) [m/s^2]
%     ref               the calm cell the requirement is taken from: the
%                       ramp-0 cell of the same filter (for OU cells the
%                       'truth' ramp-0 cell, the sigma -> 0 limit of the family)
%     r_star, dth_req   analytic boundary: for the ratio d.wind.ratio_req at
%                       T = t_gate the alternating TSE must stay below
%                       TSE_fix,calm/ratio_req; a tilt error dth gives
%                       g dth T^2/2, so dth_req = 2 TSE_fix,calm/(ratio_req g T^2);
%                       a wind drift r looks like the tilt r/g, so the sweep can
%                       help only if r_eff < r_star = g dth_req (necessary, not
%                       sufficient). From the cell itself if its calm cell was not run.
%     r_15              the drift rate where the ratio is predicted to fall to
%                       ratio_req when both policies take the drift-aliased
%                       tilt on top of their calm errors (RMS sum):
%                       (2/T^2) sqrt((F^2 - req^2 A^2)/(req^2 - 1)), F, A the
%                       calm fixed and alternating TSE (NaN if the calm ratio
%                       is already below req)
%   s.boundary(f): for the ramp family with filter f, the drift rate where
%   the 60 s ratio crosses d.wind.ratio_req (log-linear interpolation; NaN if
%   it never does), next to r_star and r_15 of its calm cell.
if nargin < 2
    out_md = '';
end
p = res.params;
d = res.diag;
t_loss = p.outage.t_loss;
T = p.proto2d.t_gate;
t = res.t - t_loss;
k = arrayfun(@(tt) find(t >= tt - 1e-9, 1, 'first'), d.t_report);
kg = find(t >= T - 1e-9, 1, 'first');
N = numel(res.seeds);
s.N = N;
s.t_report = d.t_report;
s.band = 2*[gammaincinv(0.025, 4*N/2), gammaincinv(0.975, 4*N/2)]/N;
after = t > 1e-9;
wa = after & t <= T + 1e-9;
j0 = find(t >= -1e-9, 1, 'first');
run_cells = res.idx;
if isfield(res, 'done')
    run_cells = res.done;
end
for c = run_cells
    cs = res.cells(c);
    v = res.cell(c);
    Tf = v.tse(:, :, 1);
    Ta = v.tse(:, :, 2);
    e.name = cs.name;
    e.family = cs.family;
    e.filter = cs.filter;
    e.sigma = cs.wind.sigma;
    e.tau = cs.wind.tau;
    e.ramp = cs.wind.ramp;
    e.r_eff = cs.r_eff;
    e.tse_fix = sqrt(mean(Tf(:, k).^2, 1));
    e.tse_alt = sqrt(mean(Ta(:, k).^2, 1));
    e.ratio = e.tse_fix./e.tse_alt;
    e.ci = zeros(2, numel(k));
    for i = 1:numel(k)
        e.ci(:, i) = boot_ratio(Tf, Ta, k(i), d);
    end
    Gf = v.tilt_err(:, :, 1);
    Ga = v.tilt_err(:, :, 2);
    e.tilt_rms = [sqrt(mean(mean(Gf(:, after).^2, 2))), sqrt(mean(mean(Ga(:, after).^2, 2)))];
    e.tilt_tloss = sqrt(mean(Ga(:, j0).^2));
    e.nees_after = [in_band(v.nees(:, :, 1), wa, s.band), in_band(v.nees(:, :, 2), wa, s.band)];
    e.tse_fix_gate = sqrt(mean(Tf(:, kg).^2));
    e.tse_alt_gate = sqrt(mean(Ta(:, kg).^2));
    e.ref = '';
    e.dth_req = NaN;
    e.r_star = NaN;
    e.r_15 = NaN;
    e.ratio_gate = sqrt(mean(Tf(:, kg).^2)/mean(Ta(:, kg).^2));
    e.ci_gate = boot_ratio(Tf, Ta, kg, d);
    if isfield(s, 'cell')
        s.cell(end+1) = e;
    else
        s.cell = e;
    end
end
% Requirement from the calm cell (ramp 0) of the same filter; OU uses the 'truth' one.
req = d.wind.ratio_req;
for c = 1:numel(s.cell)
    f = s.cell(c).filter;
    j = find(strcmp({s.cell.family}, 'ramp') & strcmp({s.cell.filter}, f) & [s.cell.ramp] == 0, 1);
    if isempty(j)
        j = c;
    end
    F = s.cell(j).tse_fix_gate;
    A = s.cell(j).tse_alt_gate;
    s.cell(c).ref = s.cell(j).name;
    s.cell(c).dth_req = 2*F/(req*p.g*T^2);
    s.cell(c).r_star = p.g*s.cell(c).dth_req;
    if F > req*A
        s.cell(c).r_15 = 2/T^2*sqrt((F^2 - req^2*A^2)/(req^2 - 1));
    end
end
fams = unique({s.cell(strcmp({s.cell.family}, 'ramp')).filter});
s.boundary = struct([]);
for i = 1:numel(fams)
    sel = strcmp({s.cell.family}, 'ramp') & strcmp({s.cell.filter}, fams{i});
    cc = s.cell(sel);
    [r, o] = sort([cc.ramp]);
    y = [cc(o).ratio_gate];
    b.filter = fams{i};
    b.r_cross = crossing(r, y, d.wind.ratio_req);
    b.r_star = cc(1).r_star;
    b.r_15 = cc(1).r_15;
    if isempty(s.boundary)
        s.boundary = b;
    else
        s.boundary(end+1) = b;
    end
end
print_table(s, d, T, out_md);
end

function rc = crossing(r, y, level)
% First drift rate where y falls below level, log-linear in r between samples
% (the r = 0 sample is placed at half the smallest positive rate).
rc = NaN;
if ~any(r > 0)
    return;
end
x = r;
x(x <= 0) = min(r(r > 0))/2;
for i = 1:numel(y) - 1
    if y(i) >= level && y(i+1) < level
        a = (y(i) - level)/(y(i) - y(i+1));
        rc = exp(log(x(i)) + a*(log(x(i+1)) - log(x(i))));
        return;
    end
end
end

function ci = boot_ratio(Tf, Ta, k, d)
% 95% percentile interval of RMS(Tf(:,k))/RMS(Ta(:,k)), seeds resampled in pairs.
rs = rand_stream(d.boot_seed);
n = size(Tf, 1);
idx = ceil(n*stream_rand(rs, n, d.boot_n));
Xf = reshape(Tf(idx(:), k), n, d.boot_n);
Xa = reshape(Ta(idx(:), k), n, d.boot_n);
r = sort(sqrt(mean(Xf.^2, 1)./mean(Xa.^2, 1)));
ci = r([ceil(0.025*d.boot_n), floor(0.975*d.boot_n)]);
end

function f = in_band(X, w, band)
a = mean(X, 1);
f = mean(a(w) >= band(1) & a(w) <= band(2));
end

function print_table(s, d, T, out_md)
L = {};
tr = sprintf('%g/', d.t_report);
tr = tr(1:end-1);
L{end+1} = sprintf(['Wind non-stationarity sweep on %s (sweep also with GNSS), N = %d development seeds, ', ...
    'both policies; times after t_loss; logged only, no gate decision. r* = g dth_req, ', ...
    'dth_req = 2 TSE_fix(%g s)/(%.1f g T^2).'], d.wind.base, s.N, T, d.wind.ratio_req);
L{end+1} = '';
L{end+1} = sprintf(['| cell | filter gust model | r_eff [m/s^2] | ratio fixed/alt at %s s | 95%% CI at %s s | ', ...
    'RMS TSE fixed / alt at %g s [m] | tilt err RMS after t_loss fixed / alt [mrad] | tilt err at t_loss [mrad] | ', ...
    'NEES in band (0,%g] s fixed / alt | r* [m/s^2] (dth_req [mrad]), from | r_eff < r* | ratio >= %.1f at %g s |'], ...
    tr, tr, T, T, d.wind.ratio_req, T);
L{end+1} = ['|', repmat('---|', 1, 11)];
for c = 1:numel(s.cell)
    e = s.cell(c);
    ci = strjoin(arrayfun(@(i) sprintf('%.2f-%.2f', e.ci(1, i), e.ci(2, i)), 1:size(e.ci, 2), ...
        'UniformOutput', false), ' / ');
    kg = find(d.t_report == T, 1);
    L{end+1} = sprintf('| %s | %s | %.4f | %s | %s | %.0f / %.0f | %.1f / %.1f | %.1f | %.0f%% / %.0f%% | %.4f (%.2f), %s | %s | %s |', ...
        e.name, e.filter, e.r_eff, strjoin(arrayfun(@(x) sprintf('%.2f', x), e.ratio, 'UniformOutput', false), ' / '), ...
        ci, e.tse_fix(kg), e.tse_alt(kg), 1e3*e.tilt_rms, 1e3*e.tilt_tloss, 100*e.nees_after, ...
        e.r_star, 1e3*e.dth_req, e.ref, yesno(e.r_eff < e.r_star), verdict(e.ci_gate, d.wind.ratio_req)); %#ok<AGROW>
end
L{end+1} = '';
for i = 1:numel(s.boundary)
    b = s.boundary(i);
    L{end+1} = sprintf(['Ramp family, filter %s: the %g s ratio crosses %.1f at r = %s m/s^2; ', ...
        'analytic r* = %.4f m/s^2, r_1.5 (both policies drift) = %s m/s^2.'], ...
        b.filter, T, d.wind.ratio_req, num2str(b.r_cross, '%.4f'), b.r_star, num2str(b.r_15, '%.4f')); %#ok<AGROW>
end
txt = strjoin(L, sprintf('\n'));
fprintf('%s\n', txt);
if ~isempty(out_md)
    fid = fopen(out_md, 'w');
    fprintf(fid, '# Wind non-stationarity sweep (diagnostic, no gate decision)\n\n%s\n', txt);
    fclose(fid);
    fprintf('Wrote %s\n', out_md);
end
end

function s = yesno(b)
if b
    s = 'yes';
else
    s = 'no';
end
end

function s = verdict(ci, level)
if ci(1) >= level
    s = 'yes (CI above)';
elseif ci(2) < level
    s = 'no (CI below)';
else
    s = 'undecided (CI spans)';
end
end
