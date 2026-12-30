function S = enve_summary()
%ENVE_SUMMARY Stage ENV-E pilot readings (analysis/staged/env/ENVE_criteria.md) from results/env/enve_*.
%   Flying estimators: kdhold, kdall, E0 ('std'). The E0-flown flights in light and moderate wind are
%   those of the ENV-D pilot (envd_*_clstd_*). Prints the readings and the pre-registered decision;
%   writes results/env/enve_summary.mat.
root = add_project_paths();
addpath(fullfile(root, 'checks'));
od = fullfile(root, 'results', 'env');
[conds, seeds, e_stop] = enve_cells();
H = conds(1).horizon;
epsm = [25 50 100];             % [m] CHECK: ENV-E criteria
tq = [120 300];                 % [s] CHECK: ENV-E criteria
t50_min = 1.00;                 % CHECK: pooled HL T50 kdhold / kdall, lower limit
e300_max = 1.15;                % CHECK: pooled HL deviation at 300 s kdhold / kdall, upper limit
names = {'kdhold', 'kdall', 'std'};
[~, iu] = unique({conds.wind}, 'stable');
cells = conds(iu);
nc = numel(cells);
ns = numel(seeds);
nm = numel(names);
Tf = NaN(nc, ns, nm, numel(epsm));  % flying: time to the first deviation above eps
Df = NaN(nc, ns, nm, numel(epsm));  % flying: true ground distance at that time
Ef = NaN(nc, ns, nm, numel(tq));    % flying: deviation at tq
Tp = NaN(nc, ns, 1, numel(epsm));   % kdhold passive on the kdall-flown flight
div = zeros(nc, nm, 2);             % diverged flights: before / after the loss
nfl = zeros(nc, nm);                % flights read
tag = cell(nc, 1);
for ic = 1:nc
    c = cells(ic);
    tag{ic} = sprintf('%s_v%d_%s_%s', c.wind, round(c.speed), c.model, c.yaw);
    for is = 1:ns
        for im = 1:nm
            f = fullfile(od, sprintf('enve_%s_cl%s_%d.mat', tag{ic}, names{im}, seeds(is)));
            if ~exist(f, 'file') && strcmp(names{im}, 'std')
                f = fullfile(od, sprintf('envd_%s_clstd_%d.mat', tag{ic}, seeds(is)));
            end
            if ~exist(f, 'file')
                continue;
            end
            Z = load(f);
            if ~isfield(Z.r, 'mis')
                continue;
            end
            nfl(ic, im) = nfl(ic, im) + 1;
            e = Z.r.mis.S0(1).env;
            td = Z.r.mis.S0(1).diverged - Z.r.t_loss;   % [s] after the loss; NaN if not diverged
            if isfinite(td)
                div(ic, im, 1 + (td >= 0)) = div(ic, im, 1 + (td >= 0)) + 1;
            end
            [Tf(ic, is, im, :), Df(ic, is, im, :)] = t_eps(e.t, e.d, e.e(1, :), epsm, H, td);
            Ef(ic, is, im, :) = e_at(e.t, e.e(1, :), tq, e_stop, td);
            j = find(strcmp(Z.r.bank, 'kdhold'), 1);
            if strcmp(names{im}, 'kdall') && ~isempty(j)
                Tp(ic, is, 1, :) = t_eps(e.t, e.d, e.e(j + 1, :), epsm, H, td);
            end
        end
    end
end
spd = reshape([cells.speed], [], 1);
Vr = Df(:, :, :, 2)./Tf(:, :, :, 2)./repmat(spd, [1 ns nm]);   % true ground speed up to T50 / commanded
% --- paired HL ratios: per cell (rows 1..nc) and pooled over the cells (row nc + 1) ---------------
Tk = pool(Tf(:, :, 1, :));
Rt_k = ratio(Tk, pool(Tf(:, :, 2, :)), H);          % T_eps kdhold / kdall
Rt_e = ratio(Tk, pool(Tf(:, :, 3, :)), H);          % T_eps kdhold / E0
Rt_a = ratio(pool(Tf(:, :, 2, :)), pool(Tf(:, :, 3, :)), H);   % T_eps kdall / E0
Ek = pool(Ef(:, :, 1, :));
Re_k = ratio(Ek, pool(Ef(:, :, 2, :)), e_stop);     % deviation kdhold / kdall
Re_e = ratio(Ek, pool(Ef(:, :, 3, :)), e_stop);     % deviation kdhold / E0
Re_a = ratio(pool(Ef(:, :, 2, :)), pool(Ef(:, :, 3, :)), e_stop);
Pp = ratio(pool(Tp), Tk, H);                        % kdhold passive on kdall's flight / kdhold flying
rows = [tag; {'POOLED'}];
fprintf('ENV-E pilot (Octave, dev seeds %d-%d, closed loop, %d s branch)\n', seeds(1), seeds(end), H);
fprintf('flights read (kdhold / kdall / E0 flying):');
for ic = 1:nc
    fprintf('  %s %d / %d / %d;', cells(ic).wind, nfl(ic, 1), nfl(ic, 2), nfl(ic, 3));
end
fprintf('\ndiverged flights (before / after the loss):');
for im = 1:nm
    fprintf('  %s %d / %d;', names{im}, sum(div(:, im, 1)), sum(div(:, im, 2)));
end
fprintf('\n');
prt('T25 kdhold / kdall', Rt_k, 1, rows); prt('T50 kdhold / kdall', Rt_k, 2, rows);
prt('T100 kdhold / kdall', Rt_k, 3, rows);
prt('deviation at 120 s kdhold / kdall', Re_k, 1, rows); prt('deviation at 300 s kdhold / kdall', Re_k, 2, rows);
prt('T25 kdhold / E0', Rt_e, 1, rows); prt('T50 kdhold / E0', Rt_e, 2, rows); prt('T100 kdhold / E0', Rt_e, 3, rows);
prt('deviation at 120 s kdhold / E0', Re_e, 1, rows); prt('deviation at 300 s kdhold / E0', Re_e, 2, rows);
prt('T50 kdall / E0', Rt_a, 2, rows); prt('deviation at 300 s kdall / E0', Re_a, 2, rows);
prt('T50 kdhold passive on the kdall-flown flight / kdhold flying', Pp, 2, rows);
fprintf('\nMedians per cell: T25 / T50 / T100 [s]; deviation at 120 / 300 s [m]; ground speed to T50 / commanded\n');
for ic = 1:nc
    fprintf(' %s\n', tag{ic});
    for im = 1:nm
        fprintf('  %-7s %5.0f / %5.0f / %5.0f    %6.0f / %6.0f    %.2f\n', names{im}, nmedian(Tf(ic, :, im, 1)), ...
            nmedian(Tf(ic, :, im, 2)), nmedian(Tf(ic, :, im, 3)), nmedian(Ef(ic, :, im, 1)), nmedian(Ef(ic, :, im, 2)), ...
            nmedian(Vr(ic, :, im)));
    end
end
d1 = Rt_k.hl(end, 1, 2);
d2 = Re_k.hl(end, 1, 2);
go = d1 >= t50_min && d2 <= e300_max;
verdict = 'NEGATIVE pilot';
if go
    verdict = 'GO to a full stage';
end
fprintf('\nDECISION: pooled HL T50 kdhold / kdall %.2f (>= %.2f), deviation at 300 s %.2f (<= %.2f) -> %s\n', d1, ...
    t50_min, d2, e300_max, verdict);
S = struct('tag', {tag}, 'names', {names}, 'seeds', seeds, 'eps', epsm, 'tq', tq, 'Tf', Tf, 'Df', Df, 'Ef', Ef, ...
    'Tp', Tp, 'Vr', Vr, 'div', div, 'nfl', nfl, 'Rt_k', Rt_k, 'Rt_e', Rt_e, 'Rt_a', Rt_a, 'Re_k', Re_k, 'Re_e', Re_e, ...
    'Re_a', Re_a, 'Pp', Pp, 'go', go);
save(fullfile(od, 'enve_summary.mat'), 'S', '-v7');
end

function Y = pool(X)
% rows 1..nc: the cells, NaN-padded to the pooled width; row nc + 1: all (cell, seed) pairs
[nc, ns, nm, nq] = size(X);
Y = NaN(nc + 1, nc*ns, nm, nq);
Y(1:nc, 1:ns, :, :) = X;
Y(nc + 1, :, :, :) = reshape(X, 1, nc*ns, nm, nq);
end

function prt(ttl, R, q, rows)
fprintf('\n%s: HL [95 %% CI] (pairs, differing)\n', ttl);
for i = 1:numel(rows)
    fprintf('  %-22s %.2f [%.2f, %.2f]  (%d, %d)\n', rows{i}, R.hl(i, 1, q), R.lo(i, 1, q), R.hi(i, 1, q), R.n(i, 1, q), ...
        R.nz(i, 1, q));
end
end

function [T, D] = t_eps(t, d, e, epsm, H, td)
% as ENV1D_SUMMARY: time after the loss (and true ground distance) at the first logged deviation above
% eps; censored at H if never; a diverged flight counts as beyond every eps from max(td, 0) on.
t = [0, t];
d = [0, d];
e = [0, e];
T = NaN(1, numel(epsm));
D = NaN(1, numel(epsm));
for q = 1:numel(epsm)
    j = find(e > epsm(q), 1);
    if isempty(j) && isfinite(td)
        T(q) = max(td, 0);
        D(q) = d(find(isfinite(d) & t <= max(td, 0), 1, 'last'));
    elseif isempty(j)
        T(q) = H;
        D(q) = d(find(isfinite(d), 1, 'last'));
    else
        a = (epsm(q) - e(j - 1))/(e(j) - e(j - 1));
        T(q) = t(j - 1) + a*(t(j) - t(j - 1));
        D(q) = d(j - 1) + a*(d(j) - d(j - 1));
    end
end
end

function v = e_at(t, e, tq, e_stop, td)
% as ENV1D_SUMMARY: deviation at tq; e_stop once the estimator stopped beyond it or the flight diverged
v = NaN(1, numel(tq));
for q = 1:numel(tq)
    j = find(abs(t - tq(q)) < 1e-6, 1);
    if isfinite(td) && tq(q) >= td
        v(q) = e_stop;
    elseif isempty(j)
        if ~isempty(e) && (isnan(e(end)) || e(end) > e_stop)
            v(q) = e_stop;
        end
    elseif isnan(e(j))
        v(q) = e_stop;
    else
        v(q) = min(e(j), e_stop);
    end
end
end

function R = ratio(X, Y, cap)
% as ENV1D_SUMMARY: paired HL ratio X / Y with 95 % CI per (row, main, column); pairs capped in both are
% left out; nz = pairs with a non-zero log ratio
sz = [size(X, 1), size(X, 3), size(X, 4)];
R = struct('hl', NaN(sz), 'lo', NaN(sz), 'hi', NaN(sz), 'n', zeros(sz), 'nz', zeros(sz));
for ic = 1:sz(1)
    for im = 1:sz(2)
        for q = 1:sz(3)
            a = X(ic, :, im, q);
            b = Y(ic, :, im, q);
            k = ~isnan(a) & ~isnan(b) & a > 0 & b > 0 & ~(a >= cap & b >= cap);
            lr = log(a(k)./b(k));
            R.n(ic, im, q) = sum(k);
            R.nz(ic, im, q) = sum(lr ~= 0);
            if sum(k) >= 5 && R.nz(ic, im, q) >= 1
                [~, ~, hl, ci] = wsr_hl(lr);
                R.hl(ic, im, q) = exp(hl); R.lo(ic, im, q) = exp(ci(1)); R.hi(ic, im, q) = exp(ci(2));
            elseif sum(k) >= 5
                R.hl(ic, im, q) = 1; R.lo(ic, im, q) = 1; R.hi(ic, im, q) = 1;
            end
        end
    end
end
end

function m = nmedian(x)
x = x(~isnan(x));
m = NaN;
if ~isempty(x)
    m = median(x);
end
end
