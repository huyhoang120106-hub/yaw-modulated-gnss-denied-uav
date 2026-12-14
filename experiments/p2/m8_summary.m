function S = m8_summary(od, set, seeds, mrset)
%M8_SUMMARY Stage M8 (analysis/staged/env/M8_criteria.md; development, no gate): per flight, from the same regain,
%   the second pass after the cruise leg (MR's, 'cruise') and after the figure-eight ('f8'). L*2 per leg and W as
%   MR_SUMMARY (true distance from the loss point at the first 1 Hz error > W/2 after the entry; censored: the last
%   distance). Per cell and W: entered shares, median T_relearn, median L*2 per leg; f8 / cruise per flyer and
%   E1hd / best competitor and E1hd / E0 on each leg (paired HL, 95 % CI); the flyer's errors at the entry per leg
%   (wind, accelerometer bias, tilt, velocity; truth for the log only). Check 0: the cruise leg reproduces MR's
%   L*2 (files of set mrset, default 'mr', when present).
if nargin < 1 || isempty(od)
    od = fullfile('results', 'env');
end
if nargin < 2 || isempty(set)
    set = 'm8';
end
if nargin < 4 || isempty(mrset)
    mrset = 'mr';
end
root = add_project_paths();
addpath(fullfile(root, 'checks'));
[~, s0, ~, cells, mains] = m8_cells();
if nargin < 3 || isempty(seeds)
    seeds = s0;
end
Wv = [20 50];                       % [m] CHECK: as G3d
Lfloor = 1;                         % [m] CHECK: as G3d
legs = {'cruise', 'f8'};
fl = {mains.name};
names = {'IAE-R', 'IAE-R(s)', 'VB', 'VB(s)', 'E0 (PX4)', 'E1hd'};
ef = {'wind', 'ba', 'tilt', 'vel'};
nm = numel(fl);
ncmp = 4;                           % the four adaptive competitors (E0 reported apart)
ie0 = 5;
ie = 6;
nc = numel(cells);
ns = numel(seeds);
L2 = NaN(nc, ns, nm, 2, 2);         % cell, seed, flyer, W, leg
EN = NaN(nc, ns, nm, 2);
TR = NaN(nc, ns, nm, 2);
ER = NaN(nc, ns, nm, 2, numel(ef));
Mi = zeros(1, nm);
rep = [0 0];                        % check 0: [compared, mismatched] (L*2 cruise against MR's file)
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
            if ~isfield(Z.r, 'mis') || ~isfield(Z.r.mis, 'mr')
                continue;
            end
            j = find(strcmp(Z.r.bank, fl{im}), 1);
            mr = Z.r.mis.mr;
            for y = 1:numel(mr)
                il = find(strcmp(legs, mr(y).leg), 1);
                if isempty(il)
                    continue;
                end
                EN(ic, is, im, il) = mr(y).entered;
                TR(ic, is, im, il) = mr(y).T_relearn;
                if mr(y).entered && ~isempty(mr(y).S)
                    L2(ic, is, im, :, il) = l2(mr(y), Z.r.t_loss, j, Wv);
                    for q = 1:numel(ef)
                        ER(ic, is, im, il, q) = mr(y).err.(ef{q});
                    end
                end
            end
            fm = fullfile(od, sprintf('%s_%s_Y0_cl%s_%d.mat', mrset, tag, fl{im}, seeds(is)));
            if exist(fm, 'file')
                Zm = load(fm);
                k0 = find([Zm.r.mis.mr.man] == 0, 1);
                a = NaN(1, 2);
                if ~isempty(k0) && Zm.r.mis.mr(k0).entered && ~isempty(Zm.r.mis.mr(k0).S)
                    a = l2(Zm.r.mis.mr(k0), Zm.r.t_loss, j, Wv);
                end
                b = reshape(L2(ic, is, im, :, 1), 1, 2);
                rep(1) = rep(1) + 1;
                rep(2) = rep(2) + ~isequaln(round(a*1e6), round(b*1e6));
            end
        end
    end
end
fprintf('M8: lose GNSS, return (nose held), re-learn by the cruise leg or the figure-eight, re-enter; seeds %d-%d\n', ...
    seeds(1), seeds(end));
fprintf('missing files per flyer (%s): %s\n', strjoin(names, ', '), mat2str(Mi));
fprintf('check 0, the cruise leg reproduces MR''s L*2: %d flights compared, %d mismatched\n', rep(1), rep(2));
for ic = 1:nc
    c = cells(ic);
    fprintf('\n%s_%s\n', c.wind, c.model);
    fprintf('  flyer      entered cruise / f8 | median T_relearn cruise / f8 [s] | median errors at the entry, cruise -> f8: wind [m/s], b_a [m/s^2], tilt [mrad], velocity [m/s]\n');
    for im = 1:nm
        e = reshape(ER(ic, :, im, :, :), ns, 2, numel(ef));
        md = NaN(2, numel(ef));
        for il = 1:2
            for q = 1:numel(ef)
                md(il, q) = nmedian(e(:, il, q));
            end
        end
        fprintf('  %-9s  %.2f / %.2f | %4.0f / %4.0f | %.2f -> %.2f, %.3f -> %.3f, %.1f -> %.1f, %.2f -> %.2f\n', ...
            names{im}, nmean(EN(ic, :, im, 1)), nmean(EN(ic, :, im, 2)), nmedian(TR(ic, :, im, 1).'), ...
            nmedian(TR(ic, :, im, 2).'), md(1, 1), md(2, 1), md(1, 2), md(2, 2), 1e3*md(1, 3), 1e3*md(2, 3), ...
            md(1, 4), md(2, 4));
    end
    for q = 1:2
        fprintf('  W %d m\n', Wv(q));
        fprintf('    flyer      median L*2 cruise / f8 | f8 / cruise HL [95 %% CI]\n');
        for im = 1:nm
            R = hlr(L2(ic, :, im, q, 2).', L2(ic, :, im, q, 1).', Lfloor);
            fprintf('    %-9s  %5.0f / %5.0f | %.2f [%.2f, %.2f] (%d)\n', names{im}, nmedian(L2(ic, :, im, q, 1).'), ...
                nmedian(L2(ic, :, im, q, 2).'), R.hl, R.lo, R.hi, R.n);
        end
        for il = 1:2
            md2 = arrayfun(@(m) nmedian(L2(ic, :, m, q, il).'), 1:nm);
            [~, ib] = max(md2(1:ncmp));
            R = hlr(L2(ic, :, ie, q, il).', L2(ic, :, ib, q, il).', Lfloor);
            fprintf('    %-6s E1hd / best (%s) HL %.2f [%.2f, %.2f] (%d)', legs{il}, names{ib}, R.hl, R.lo, R.hi, R.n);
            R = hlr(L2(ic, :, ie, q, il).', L2(ic, :, ie0, q, il).', Lfloor);
            fprintf('; E1hd / E0 (PX4) HL %.2f [%.2f, %.2f] (%d)\n', R.hl, R.lo, R.hi, R.n);
        end
    end
end
S = struct('L2', L2, 'entered', EN, 'T_relearn', TR, 'err', ER, 'rep', rep);
end

function L = l2(o, t_loss, j, Wv)
% L*2 per W from a re-learning record o (MR_SUMMARY's rule).
L = NaN(1, numel(Wv));
e2 = o.S.env;
k = e2.t > o.t_entry - t_loss;
dk = e2.d(k);
if isempty(dk)
    return;
end
for q = 1:numel(Wv)
    kk = find(e2.e(j + 1, k) > Wv(q)/2, 1);
    if isempty(kk)
        L(q) = dk(end);
    else
        L(q) = dk(kk);
    end
end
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
