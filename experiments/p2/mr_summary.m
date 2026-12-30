function S = mr_summary(od, set, seeds)
%MR_SUMMARY Stage MR (analysis/staged/env/MR_criteria.md; development, no gate): GNSS lost at an unforeseen point,
%   return at once, re-learn in the GNSS zone, re-enter. Per flight and W (20, 50 m): the return per manoeuvre (0 nose
%   held, 1 nose turned): safe = back in the GNSS zone with the flyer's largest error before the regain <= W/2; the
%   first pass L*1 (the straight branch S0, as G3d, speed fault as G3f); the second pass L*2 = the true distance from
%   the loss point at the first 1 Hz error > W/2 after the entry (censored at the horizon: the last distance). Per cell
%   and W: safe-return shares, medians, L*2 / L*1 per flyer, E1hd / best competitor and E1hd / E0 on L*2 (paired HL).
if nargin < 1 || isempty(od)
    od = fullfile('results', 'env');
end
if nargin < 2 || isempty(set)
    set = 'mr';
end
root = add_project_paths();
addpath(fullfile(root, 'checks'));
[conds, s0, ~, cells, mains] = mr_cells();
if nargin < 3 || isempty(seeds)
    seeds = s0;
end
H = conds(1).horizon;
Wv = [20 50];                       % [m] CHECK: as G3d
Lfloor = 1;                         % [m] CHECK: as G3d
fl = {mains.name};
names = {'IAE-R', 'IAE-R(s)', 'VB', 'VB(s)', 'E0 (PX4)', 'E1hd'};
nm = numel(fl);
ncmp = 4;                           % the four adaptive competitors (E0 reported apart)
ie0 = 5;
ie = 6;
nc = numel(cells);
ns = numel(seeds);
L1 = NaN(nc, ns, nm, 2);
L2 = NaN(nc, ns, nm, 2);
SR = NaN(nc, ns, nm, 2, 2);         % safe return: cell, seed, flyer, W, manoeuvre
EN = NaN(nc, ns, nm);               % entered
TR = NaN(nc, ns, nm);               % re-learning leg time [s]
Mi = zeros(1, nm);
for ic = 1:nc
    c = cells(ic);
    tag = sprintf('%s_v%d_%s', c.wind, round(c.speed), c.model);
    for is = 1:ns
        for im = 1:nm
            f = fullfile(od, sprintf('%s_%s_Y0_cl%s_%d.mat', set, tag, fl{im}, seeds(is)));
            if ~exist(f, 'file')
                Mi(im) = Mi(im) + 1;
                continue;
            end
            Z = load(f);
            if ~isfield(Z.r, 'mis') || ~isfield(Z.r.mis, 'mr') || isempty(Z.r.mis.S0(1).env.t)
                continue;
            end
            S0 = Z.r.mis.S0(1);
            e = S0.env;
            j = find(strcmp(Z.r.bank, fl{im}), 1);
            td = S0.diverged - Z.r.t_loss;
            ks = e.t <= 30;
            vg = median(diff([0, e.d(ks)])./diff([0, e.t(ks)]));
            if ~(isfinite(td) && td < 0) && abs(vg/c.speed - 1) > 0.5
                td = -1;                % speed fault (as G3f)
            end
            [~, L1(ic, is, im, :)] = t_eps(e.t, e.d, e.e(j + 1, :), Wv/2, H, td);
            mr = Z.r.mis.mr;
            for y = 1:numel(mr)
                for q = 1:2
                    SR(ic, is, im, q, mr(y).man + 1) = mr(y).regained && mr(y).emax_ret <= Wv(q)/2;
                end
                if mr(y).man == 0
                    EN(ic, is, im) = mr(y).entered;
                    if isfield(mr(y), 'T_relearn')
                        TR(ic, is, im) = mr(y).T_relearn;
                    end
                    if mr(y).entered && ~isempty(mr(y).S)
                        e2 = mr(y).S.env;
                        te = mr(y).t_entry - Z.r.t_loss;
                        k = e2.t > te;
                        for q = 1:2
                            kk = find(e2.e(j + 1, k) > Wv(q)/2, 1);
                            dk = e2.d(k);
                            if isempty(dk)
                                continue;
                            elseif isempty(kk)
                                L2(ic, is, im, q) = dk(end);
                            else
                                L2(ic, is, im, q) = dk(kk);
                            end
                        end
                    end
                end
            end
        end
    end
end
fprintf('MR: lose GNSS, return at once, re-learn (cruise leg), re-enter; seeds %d-%d\n', seeds(1), seeds(end));
fprintf('missing files per flyer (%s): %s\n', strjoin(names, ', '), mat2str(Mi));
for ic = 1:nc
    c = cells(ic);
    fprintf('\n%s_%s\n', c.wind, c.model);
    for q = 1:2
        fprintf('  W %d m\n', Wv(q));
        fprintf('    flyer      safe return held / turned | entered | median T_relearn [s] | median L*1 | median L*2 | L*2 / L*1 HL [95 %% CI]\n');
        md2 = NaN(1, nm);
        for im = 1:nm
            a = L2(ic, :, im, q).';
            b = L1(ic, :, im, q).';
            md2(im) = nmedian(a);
            R = hlr(a, b, Lfloor);
            fprintf('    %-9s  %.2f / %.2f | %.2f | %4.0f | %5.0f | %5.0f | %.2f [%.2f, %.2f] (%d)\n', names{im}, ...
                nmean(SR(ic, :, im, q, 1)), nmean(SR(ic, :, im, q, 2)), nmean(EN(ic, :, im)), nmedian(TR(ic, :, im).'), ...
                nmedian(b), md2(im), ...
                R.hl, R.lo, R.hi, R.n);
        end
        [~, ib] = max(md2(1:ncmp));
        R = hlr(L2(ic, :, ie, q).', L2(ic, :, ib, q).', Lfloor);
        fprintf('    second pass: E1hd / best (%s) HL %.2f [%.2f, %.2f] (%d)', names{ib}, R.hl, R.lo, R.hi, R.n);
        R = hlr(L2(ic, :, ie, q).', L2(ic, :, ie0, q).', Lfloor);
        fprintf('; E1hd / E0 (PX4) HL %.2f [%.2f, %.2f] (%d)\n', R.hl, R.lo, R.hi, R.n);
    end
end
S = struct('L1', L1, 'L2', L2, 'safe', SR, 'entered', EN);
end

function R = hlr(a, b, Lf)
% Paired HL ratio a / b with 95 % CI (WSR_HL on log ratios), floored at Lf.
a(a < Lf) = Lf;
b(b < Lf) = Lf;
k = ~isnan(a) & ~isnan(b);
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

function m = nmean(x)
x = x(~isnan(x));
m = NaN;
if ~isempty(x)
    m = mean(x);
end
end
