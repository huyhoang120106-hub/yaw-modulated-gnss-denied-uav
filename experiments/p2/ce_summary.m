function S = ce_summary(od, set_g, set_c, seeds, cfg)
%CE_SUMMARY Stage CE (analysis/staged/env/CE_criteria.md): the ceiling on G3f's own flights (diagnosis, no gate).
%   Reads the ten G3f flyers (set set_g, default 'g3f') and the two oracles (set set_c, default 'ce'; e1ho_d the
%   truth drag law, e1ho_dwb drag + the state at the loss) on the same cells and seeds. L*_W exactly as
%   G3F_SUMMARY (speed fault: L* = 0). Per cell and W, paired HL ratios with 95 % CIs: E1h / best competitor,
%   ceiling / best, ceiling / E1h, drag / E1h, ceiling / drag. Labels: ROOM (ceiling / best CI lower > 1.15 at
%   both W), AT CEILING (CI upper < 1.15 at both W), BEYOND E1h's CEILING (CI upper < 1 at either W), else
%   UNCERTAIN; where E1h is behind (E1h / best CI upper < 1): DRAG (drag / E1h CI lower > 1.15), STATE (ceiling
%   / drag CI lower > 1.15), AFTER THE LOSS (neither, cell BEYOND), else UNRESOLVED.
%   cfg (optional; stage CE2): struct(test_set, test_name, test_label, oracle_cells): the flyer under test (in place
%   of G3f's E1h) and the oracle pair (in place of CE's), e.g. E1hd (set 'rd') with E1hd's oracles (CE2_CELLS).
if nargin < 1 || isempty(od)
    od = fullfile('results', 'env');
end
if nargin < 2 || isempty(set_g)
    set_g = 'g3f';
end
if nargin < 3 || isempty(set_c)
    set_c = 'ce';
end
root = add_project_paths();
addpath(fullfile(root, 'checks'));
[conds, s0, ~, cells, mg] = g3f_cells();
[~, ~, ~, ~, mc] = ce_cells();
if nargin < 4 || isempty(seeds)
    seeds = s0;
end
H = conds(1).horizon;
Wv = [20 50];                       % [m] CHECK: corridor widths (as G3d)
Lfloor = 1;                         % [m] CHECK: L* floor of the log ratio (as G3d)
sp_tol = 0.5;                       % [-] CHECK: speed fault as G3f
sp_T = 30;                          % [s] CHECK: speed fault window as G3f
thr = 1.15;                         % [-] CHECK: the headroom threshold (as OHR)
names = {'E0', 'A2', 'Crocoll', 'IAE-R', 'IAE-R(s)', 'IAE-Q', 'IAE-Q(s)', 'VB', 'VB(s)', 'E1h', 'drag oracle', 'ceiling'};
if nargin >= 5 && ~isempty(cfg)
    [~, ~, ~, ~, mc] = cfg.oracle_cells();
end
fly = [repmat({set_g}, 1, numel(mg)), repmat({set_c}, 1, numel(mc))];
mn = [{mg.name}, {mc.name}];
if nargin >= 5 && ~isempty(cfg)
    fly{10} = cfg.test_set;         % the flyer under test replaces G3f's E1h
    mn{10} = cfg.test_name;
    names{10} = cfg.test_label;
end
nm = numel(mn);
ncmp = 9;
ie = 10;
id = 11;
ic_ = 12;
nc = numel(cells);
ns = numel(seeds);
D = NaN(nc, ns, nm, 2);
T = NaN(nc, ns, nm, 2);
DV = zeros(nc, nm, 2);
Mi = zeros(nc, nm);
tags = cell(1, nc);
for ic = 1:nc
    c = cells(ic);
    tags{ic} = sprintf('%s_v%d_%s', c.wind, round(c.speed), c.model);
    for im = 1:nm
        for is = 1:ns
            f = fullfile(od, sprintf('%s_%s_Y0_cl%s_%d.mat', fly{im}, tags{ic}, mn{im}, seeds(is)));
            if ~exist(f, 'file')
                Mi(ic, im) = Mi(ic, im) + 1;
                continue;
            end
            Z = load(f);
            if ~isfield(Z.r, 'mis')
                Mi(ic, im) = Mi(ic, im) + 1;
                continue;
            end
            S0 = Z.r.mis.S0(1);
            e = S0.env;
            td = S0.diverged - Z.r.t_loss;
            if ~isempty(e.t) && ~(isfinite(td) && td < 0)
                ks = e.t <= sp_T;
                vg = median(diff([0, e.d(ks)])./diff([0, e.t(ks)]));
                if abs(vg/c.speed - 1) > sp_tol
                    td = -1;        % speed fault (G3f)
                end
            end
            if isfinite(td)
                DV(ic, im, 1 + (td >= 0)) = DV(ic, im, 1 + (td >= 0)) + 1;
            end
            j = find(strcmp(Z.r.bank, mn{im}), 1);
            if isempty(e.t)
                v = zeros(1, 0);
            else
                v = e.e(j + 1, :);
            end
            [T(ic, is, im, :), D(ic, is, im, :)] = t_eps(e.t, e.d, v, Wv/2, H, td);
        end
    end
end
fprintf('CE [%s + %s]: the ceiling on G3f''s flights, seeds %d-%d (diagnosis, no gate)\n', set_g, set_c, seeds(1), seeds(end));
fprintf('missing files per flyer: %s\n', mat2str(sum(Mi, 1)));
for m = 1:nm
    fprintf('  %-11s lost control before / after the loss (incl. speed faults): %d / %d\n', names{m}, ...
        sum(DV(:, m, 1)), sum(DV(:, m, 2)));
end
lab = cell(nc, 1);
blk = cell(nc, 2);
for ic = 1:nc
    fprintf('\n%s\n', tags{ic});
    Rcb = cell(1, 2);
    for q = 1:2
        Dq = squeeze(D(ic, :, :, q));
        Tq = squeeze(T(ic, :, :, q));
        md = arrayfun(@(m) nmedian(Dq(:, m)), 1:nm);
        [~, ib] = max(md(1:ncmp));
        nmd = [names; num2cell(md)];
        fprintf('  W %2d m: median L* [m]', Wv(q));
        fprintf(' %s %.0f,', nmd{:});
        fprintf(' best competitor %s\n', names{ib});
        Reb = hlr(Dq(:, ie), Dq(:, ib), Tq(:, ie), Tq(:, ib), H, Lfloor);
        Rcb{q} = hlr(Dq(:, ic_), Dq(:, ib), Tq(:, ic_), Tq(:, ib), H, Lfloor);
        Rce = hlr(Dq(:, ic_), Dq(:, ie), Tq(:, ic_), Tq(:, ie), H, Lfloor);
        Rde = hlr(Dq(:, id), Dq(:, ie), Tq(:, id), Tq(:, ie), H, Lfloor);
        Rcd = hlr(Dq(:, ic_), Dq(:, id), Tq(:, ic_), Tq(:, id), H, Lfloor);
        pr = @(s, R) fprintf('    %-26s HL %.2f [%.2f, %.2f] (%d)\n', s, R.hl, R.lo, R.hi, R.n);
        pr(sprintf('%s / best (%s)', names{10}, names{ib}), Reb);
        pr('ceiling / best', Rcb{q});
        pr(['ceiling / ' names{10}], Rce);
        pr(['drag / ' names{10}], Rde);
        pr('ceiling / drag', Rcd);
        blk{ic, q} = '';
        if Reb.hi < 1
            if Rde.lo > thr
                blk{ic, q} = 'DRAG';
            end
            if Rcd.lo > thr
                blk{ic, q} = strtrim([blk{ic, q} ' STATE']);
            end
            if isempty(blk{ic, q})
                blk{ic, q} = 'UNRESOLVED';   % set to AFTER THE LOSS below if the cell is BEYOND
            end
        end
    end
    lo = [Rcb{1}.lo, Rcb{2}.lo];
    hi = [Rcb{1}.hi, Rcb{2}.hi];
    if any(hi < 1)
        lab{ic} = ['BEYOND ' names{10} '''s CEILING'];
    elseif all(lo > thr)
        lab{ic} = 'ROOM';
    elseif all(hi < thr)
        lab{ic} = 'AT CEILING';
    else
        lab{ic} = 'UNCERTAIN';
    end
    for q = 1:2
        if strcmp(blk{ic, q}, 'UNRESOLVED') && strncmp(lab{ic}, 'BEYOND', 6)
            blk{ic, q} = 'AFTER THE LOSS';
        end
    end
end
fprintf('\nSUMMARY (cell: label; where %s is behind at W 20 / 50, the blocking part)\n', names{10});
for ic = 1:nc
    fprintf('  %-26s %-22s %s / %s\n', tags{ic}, lab{ic}, ifelse(isempty(blk{ic, 1}), '-', blk{ic, 1}), ...
        ifelse(isempty(blk{ic, 2}), '-', blk{ic, 2}));
end
S = struct('tags', {tags}, 'names', {names}, 'D', D, 'T', T, 'label', {lab}, 'block', {blk});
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
