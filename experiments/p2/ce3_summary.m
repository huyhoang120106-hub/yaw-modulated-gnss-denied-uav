function S = ce3_summary(od, seeds, sets)
%CE3_SUMMARY Stage CE3 (analysis/staged/env/CE3_criteria.md, diagnosis): E1hd's moderate-wind gap split by the true
%   gust model. Per moderate-wind cell and W (L*_W as G3F_SUMMARY, speed fault included), paired HL ratios with 95 %
%   CIs: true gust model / drag oracle (dg / d: the gust model's share, the drag being right), ceiling / true gust
%   model (dwb / dg: what remains, the information at the loss and anything else), dg / E1hd, ceiling / E1hd, E1hd /
%   best competitor. Labels per cell: GUST MODEL if dg / d has its CI lower bound above 1.15 at either W; REST if
%   dwb / dg has its CI lower bound above 1.15 at either W; both may hold.
%   sets (optional, pilot): {competitors, E1hd, CE2 oracles, CE3 oracle}, default {'g3f', 'rd', 'ce2', 'ce3'}.
if nargin < 1 || isempty(od)
    od = fullfile('results', 'env');
end
if nargin < 3 || isempty(sets)
    sets = {'g3f', 'rd', 'ce2', 'ce3'};
end
root = add_project_paths();
addpath(fullfile(root, 'checks'));
[conds, s0, ~, cells] = ce3_cells();
if nargin < 2 || isempty(seeds)
    seeds = s0;
end
H = conds(1).horizon;
Wv = [20 50];                       % [m] CHECK: corridor widths (as G3d)
Lfloor = 1;                         % [m] CHECK: as G3d
thr = 1.15;                         % [-] CHECK: the headroom threshold (as OHR, CE, CE2)
fl = {sets{1}, 'iaer'; sets{1}, 'iaert'; sets{1}, 'vb'; sets{1}, 'vbt'; sets{2}, 'e1hd'; sets{3}, 'e1hdo_d'; ...
    sets{3}, 'e1hdo_dwb'; sets{4}, 'e1hdo_dg'};
names = {'IAE-R', 'IAE-R(s)', 'VB', 'VB(s)', 'E1hd', 'drag oracle', 'ceiling', 'true gust model'};
nm = size(fl, 1);
nc = numel(cells);
ns = numel(seeds);
D = NaN(nc, ns, nm, 2);
T = NaN(nc, ns, nm, 2);
Mi = zeros(1, nm);
for ic = 1:nc
    c = cells(ic);
    tag = sprintf('%s_v%d_%s', c.wind, round(c.speed), c.model);
    for is = 1:ns
        for im = 1:nm
            f = fullfile(od, sprintf('%s_%s_Y0_cl%s_%d.mat', fl{im, 1}, tag, fl{im, 2}, seeds(is)));
            if ~exist(f, 'file')
                Mi(im) = Mi(im) + 1;
                continue;
            end
            Z = load(f);
            if ~isfield(Z.r, 'mis') || isempty(Z.r.mis.S0(1).env.t)
                continue;
            end
            S0 = Z.r.mis.S0(1);
            e = S0.env;
            td = S0.diverged - Z.r.t_loss;
            ks = e.t <= 30;
            vg = median(diff([0, e.d(ks)])./diff([0, e.t(ks)]));
            if ~(isfinite(td) && td < 0) && abs(vg/c.speed - 1) > 0.5
                td = -1;                % speed fault (as G3f)
            end
            j = find(strcmp(Z.r.bank, fl{im, 2}), 1);
            [T(ic, is, im, :), D(ic, is, im, :)] = t_eps(e.t, e.d, e.e(j + 1, :), Wv/2, H, td);
        end
    end
end
fprintf('CE3: E1hd''s moderate-wind gap split by the true gust model; seeds %d-%d\n', seeds(1), seeds(end));
fprintf('missing files per flyer (%s): %s\n', strjoin(names, ', '), mat2str(Mi));
lab = cell(nc, 1);
for ic = 1:nc
    c = cells(ic);
    fprintf('\n%s_%s\n', c.wind, c.model);
    g = false;
    r = false;
    for q = 1:2
        Dq = reshape(D(ic, :, :, q), ns, nm);
        Tq = reshape(T(ic, :, :, q), ns, nm);
        md = arrayfun(@(m) nmedian(Dq(:, m)), 1:nm);
        [~, ib] = max(md(1:4));
        nmd = [names; num2cell(md)];
        fprintf('  W %2d m: median L* [m]', Wv(q));
        fprintf(' %s %.0f,', nmd{:});
        fprintf(' best competitor %s\n', names{ib});
        P = {8, 6, 'true gust model / drag oracle'; 7, 8, 'ceiling / true gust model'; 8, 5, 'true gust model / E1hd'; ...
            7, 5, 'ceiling / E1hd'; 5, ib, 'E1hd / best'};
        for k = 1:size(P, 1)
            R = hlr(Dq(:, P{k, 1}), Dq(:, P{k, 2}), Tq(:, P{k, 1}), Tq(:, P{k, 2}), H, Lfloor);
            fprintf('    %-30s HL %.2f [%.2f, %.2f] (%d)\n', P{k, 3}, R.hl, R.lo, R.hi, R.n);
            if k == 1 && R.lo > thr
                g = true;
            elseif k == 2 && R.lo > thr
                r = true;
            end
        end
    end
    lab{ic} = strtrim([ifelse(g, 'GUST MODEL ', ''), ifelse(r, 'REST', '')]);
    if isempty(lab{ic})
        lab{ic} = 'NEITHER';
    end
end
fprintf('\nSUMMARY (moderate-wind cell: the part that holds E1hd back)\n');
for ic = 1:nc
    fprintf('  %s_%s: %s\n', cells(ic).wind, cells(ic).model, lab{ic});
end
S = struct('D', D, 'T', T, 'label', {lab});
end

function R = hlr(a, b, ta, tb, H, Lf)
% As G3F_SUMMARY: paired HL ratio a / b with 95 % CI; pairs censored at H in both left out; floored at 1 m.
a(a < Lf) = Lf;
b(b < Lf) = Lf;
k = ~isnan(a) & ~isnan(b) & ~(ta >= H & tb >= H);
lr = log(a(k)./b(k));
R = struct('hl', NaN, 'lo', NaN, 'hi', NaN, 'n', sum(k));
if R.n >= 5 && any(lr ~= 0)
    [~, ~, hl, ci] = wsr_hl(lr(:).');
    R.hl = exp(hl);
    R.lo = exp(ci(1));
    R.hi = exp(ci(2));
elseif R.n >= 5
    R.hl = 1;
    R.lo = 1;
    R.hi = 1;
end
end

function [T, D] = t_eps(t, d, e, epsm, H, td)
% As G3F_SUMMARY: first crossing of eps (linear interpolation), censored at H; a divergence ends the branch.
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

function m = nmedian(x)
x = x(~isnan(x));
m = NaN;
if ~isempty(x)
    m = median(x);
end
end

function s = ifelse(c, a, b)
if c
    s = a;
else
    s = b;
end
end
