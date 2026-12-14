function S = o4_summary(od, set, seeds)
%O4_SUMMARY Stage O4 (analysis/staged/env/O4_criteria.md): E1i (filter-error drag calibration) against E1h.
%   Optional set (file prefix, default 'o4') and seeds (default O4_CELLS seeds): the pilot uses its own.
%   Calibration error per flight (evaluation only; truth read for logging): e = d_cal(V) / d_true(V) - 1
%   along the air flow at the truth air velocity at the loss (env.vt0), d_true from the flight's truth drag
%   law (params truth_D1, truth_D2, m_truth); 2-sigma coverage as DR (|e| <= 2 se from sig_rel). Pooled
%   over the core cells. Paired bootstrap (B resamples of the (cell, seed) pairs, fixed stream) of the
%   differences E1i - E1h in p90 |e| and in coverage. Safe distance L*_W and HL ratios as G3d.
%   ACCEPT E1i if (a) the p90 |e| difference has its 95 % CI below 0, (b) the coverage difference has its
%   95 % CI above 0, (c) no core cell and W has the L* ratio E1i / E1h with its CI below 1, (d) no file is
%   missing; else REJECT (E1h stays).
if nargin < 1 || isempty(od)
    od = fullfile('results', 'env');
end
if nargin < 2 || isempty(set)
    set = 'o4';
end
root = add_project_paths();
addpath(fullfile(root, 'checks'));
[conds, s0, ~, cells, mains, core] = o4_cells();
if nargin < 3 || isempty(seeds)
    seeds = s0;
end
H = conds(1).horizon;
Wv = [20 50];                       % [m] CHECK: stage P2 corridor widths (as G3d)
epsm = Wv/2;                        % [m] CHECK: violation = position error > W / 2 (P2)
B = 2000;                           % [-] CHECK: bootstrap resamples
bseed = 92251;                      % [-] CHECK: bootstrap stream (the block's first seed)
names = {'E1i', 'E1h'};
Lfloor = 1;                         % [m] CHECK: L* floor for the log ratio (as G3d)
nc = numel(cells);
ns = numel(seeds);
nm = numel(mains);
D = NaN(nc, ns, nm, numel(epsm));
T = NaN(nc, ns, nm, numel(epsm));
E = NaN(nc, ns, nm);
Cv = NaN(nc, ns, nm);
Fm = repmat(' ', nc, ns, nm);
DV = zeros(nc, ns, nm, 2);
Mi = zeros(nc, nm);
In = zeros(nc, nm);
tags = cell(1, nc);
for ic = 1:nc
    c = cells(ic);
    tags{ic} = sprintf('%s_v%d_%s', c.wind, round(c.speed), c.model);
    for im = 1:nm
        for is = 1:ns
            f = fullfile(od, sprintf('%s_%s_v%d_%s_Y0_cl%s_%d.mat', set, c.wind, round(c.speed), c.model, ...
                mains(im).name, seeds(is)));
            if ~exist(f, 'file')
                Mi(ic, im) = Mi(ic, im) + 1;
                continue;
            end
            Z = load(f);
            if ~isfield(Z.r, 'mis')
                In(ic, im) = In(ic, im) + 1;
                continue;
            end
            S0 = Z.r.mis.S0(1);
            e = S0.env;
            td = S0.diverged - Z.r.t_loss;
            if isfinite(td)
                DV(ic, is, im, 1 + (td >= 0)) = 1;
            end
            j = find(strcmp(Z.r.bank, mains(im).name), 1);
            if isempty(e.t)
                v = zeros(1, 0);
            else
                v = e.e(j + 1, :);
            end
            [T(ic, is, im, :), D(ic, is, im, :)] = t_eps(e.t, e.d, v, epsm, H, td);
            cl = e.e1cal;
            if ~isempty(cl) && cl.ok && isfield(e, 'vt0') && ~isempty(e.vt0)
                pr = Z.r.params;
                Vt = e.vt0;
                dtr = (pr.truth_D1*Vt + norm(Vt)*(pr.truth_D2*Vt))/pr.m_truth;
                switch cl.form
                    case 'Q'
                        dc = cl.c.*(norm(Vt)*Vt);
                    case 'M'
                        dc = cl.c(:, 1).*Vt + cl.c(:, 2).*(norm(Vt)*Vt);
                    otherwise
                        dc = cl.c.*Vt;
                end
                u = Vt/norm(Vt);
                E(ic, is, im) = (dc.'*u)/(dtr.'*u) - 1;
                se = sqrt(sum((u.^2.*abs(dc)).^2.*cl.sig_rel.^2))/abs(dtr.'*u);
                Cv(ic, is, im) = abs(E(ic, is, im)) <= 2*se;
                Fm(ic, is, im) = cl.form;
            end
        end
    end
end
miss = sum(Mi(:));
fprintf('O4 [%s]: E1i (filter-error drag calibration) against E1h, closed loop, seeds %d-%d, %d s branch\n', set, ...
    seeds(1), seeds(end), H);
fprintf('missing files: %d; infeasible flights: %d\n', miss, sum(In(:)));
for m = 1:nm
    fprintf('  %-4s lost control before / after the loss: %d / %d; forms L %d, Q %d, M %d\n', names{m}, ...
        sum(sum(DV(:, :, m, 1))), sum(sum(DV(:, :, m, 2))), sum(sum(Fm(:, :, m) == 'L')), ...
        sum(sum(Fm(:, :, m) == 'Q')), sum(sum(Fm(:, :, m) == 'M')));
end
% --- calibration (pooled over the core cells; pairs where both flights have an error) ---
a = reshape(E(core, :, 1), [], 1);
b = reshape(E(core, :, 2), [], 1);
ca = reshape(Cv(core, :, 1), [], 1);
cb = reshape(Cv(core, :, 2), [], 1);
k = isfinite(a) & isfinite(b) & isfinite(ca) & isfinite(cb);
a = abs(a(k));
b = abs(b(k));
ca = ca(k);
cb = cb(k);
np = numel(a);
okA = false;
okB = false;
if np < 2
    fprintf('\ncalibration: fewer than 2 pairs\n');
else
fprintf('\ncalibration error at cruise (|e|, %d pairs): E1i median %.3f p90 %.3f max %.3f; E1h median %.3f p90 %.3f max %.3f\n', ...
    np, median(a), qtl(a, 0.9), max(a), median(b), qtl(b, 0.9), max(b));
fprintf('2-sigma coverage: E1i %.2f, E1h %.2f\n', mean(ca), mean(cb));
rs = rand_stream(bseed);
dp = zeros(B, 1);
dcv = zeros(B, 1);
for r = 1:B
    ix = 1 + floor(stream_rand(rs, np, 1)*np);
    dp(r) = qtl(a(ix), 0.9) - qtl(b(ix), 0.9);
    dcv(r) = mean(ca(ix)) - mean(cb(ix));
end
ci_p = [qtl(dp, 0.025), qtl(dp, 0.975)];
ci_c = [qtl(dcv, 0.025), qtl(dcv, 0.975)];
okA = ci_p(2) < 0;
okB = ci_c(1) > 0;
fprintf('p90 |e| difference E1i - E1h %+.3f, 95 %% CI [%+.3f, %+.3f] -> (a) %s\n', qtl(a, 0.9) - qtl(b, 0.9), ...
    ci_p, ifelse(okA, 'met', 'NOT met'));
fprintf('coverage difference E1i - E1h %+.2f, 95 %% CI [%+.2f, %+.2f] -> (b) %s\n', mean(ca) - mean(cb), ci_c, ...
    ifelse(okB, 'met', 'NOT met'));
end
% --- safe distance ---
fprintf('\n');
dn = false(nc, numel(Wv));
for ic = 1:nc
    fprintf('%s%s\n', tags{ic}, ifelse(any(core == ic), '  (core)', ''));
    for q = 1:numel(Wv)
        Dq = squeeze(D(ic, :, :, q));
        Tq = squeeze(T(ic, :, :, q));
        md = arrayfun(@(m) nmedian(Dq(:, m)), 1:nm);
        R = hlr(Dq(:, 1), Dq(:, 2), Tq(:, 1), Tq(:, 2), H, Lfloor);
        dn(ic, q) = R.hi < 1;
        fprintf('  W %2d m: median L* [m] E1i %.0f, E1h %.0f; E1i / E1h HL %.2f [%.2f, %.2f] (%d)%s\n', Wv(q), md, ...
            R.hl, R.lo, R.hi, R.n, ifelse(dn(ic, q), ' DOWN', ''));
    end
end
okC = ~any(any(dn(core, :)));
ok = okA && okB && okC && miss == 0;
fprintf('\n(a) %s, (b) %s, (c) core cells x W with E1i below E1h: %d; missing %d\n', ifelse(okA, 'met', 'NOT met'), ...
    ifelse(okB, 'met', 'NOT met'), sum(sum(dn(core, :))), miss);
fprintf('DECISION O4: %s\n', ifelse(ok, 'ACCEPT E1i', 'REJECT (E1h stays)'));
S = struct('tags', {tags}, 'names', {names}, 'D', D, 'T', T, 'E', E, 'Cv', Cv, 'Fm', Fm, 'DV', DV, 'dn', dn, ...
    'decision', ifelse(ok, 'ACCEPT', 'REJECT'));
end

function y = qtl(x, p)
% Quantile p of x (linear interpolation between order statistics; base MATLAB, no toolbox).
x = sort(x(:));
r = 1 + p*(numel(x) - 1);
y = x(floor(r)) + (r - floor(r))*(x(min(floor(r) + 1, numel(x))) - x(floor(r)));
end

function R = hlr(a, b, ta, tb, H, Lf)
% Paired HL ratio a / b with 95 % CI (WSR_HL on log ratios); pairs censored at H in both left out; L* = 0
% (lost before the loss) floored at 1 m (G3c).
a(a < Lf) = Lf;                     % NaN (missing / infeasible) stays NaN: MAX would turn it into Lf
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
% As ENV1D_SUMMARY / ENVG_SUMMARY: first crossing of eps (linear interpolation), censored at H; a
% divergence ends the branch at td.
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
