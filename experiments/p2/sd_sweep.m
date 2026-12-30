function sd_sweep(od)
%SD_SWEEP Stage SD, follow-up (analysis/staged/env/SD.md, written before it is run): two checks of SD's logged
%   reading, no flights. (1) The confidence scale c on a fine grid (0.8:0.05:4): per flyer, class and W the largest
%   mean safe distance with danger <= 5 % and <= 10 %, and its c (SD's grid 0.5..4 had steps of 0.5 near 1).
%   (2) Danger at the stop moment only (|e| > W/2 at the stop sample) next to SD's danger at any moment up to the
%   stop, at c = 1: the gap is the first-passage share. (3) At the entry and 10 s after it: the median true error |e|
%   and own bound r95 (c = 1), i.e. where the W 20 decision falls. Flyers: E2 v2, E2, the competitors, E1h q x10, E1hd.
if nargin < 1 || isempty(od)
    od = fullfile('results', 'env');
end
root = add_project_paths();
addpath(fullfile(root, 'checks'));
[conds, seeds, ~, cells] = s3_cells();
tab = conds(1).seg_table;
CHI2_95 = 5.991;                    % SOURCE: chi-square, 2 degrees of freedom, 95 % quantile
CF = 0.8:0.05:4;                    % CHECK: SD.md follow-up
Wv = [20 50];
fl = {'e2o', 'e2', 'e0p', 'iaer', 'iaert', 'vb', 'vbt', 'e1hqw10', 'e1hd'};
names = {'E2 v2', 'E2', 'E0 (PX4)', 'IAE-R', 'IAE-R(s)', 'VB', 'VB(s)', 'E1h q x10', 'E1hd'};
nf = numel(fl);
ns = numel(seeds);
D = NaN(ns, nf, 2, numel(CF));
G = D;
GS = NaN(ns, nf, 2);
EB = NaN(ns, nf, 4);                % |e|, r95 at the entry; |e|, r95 at 10 s
i1 = find(abs(CF - 1) < 1e-9);
for is = 1:ns
    for im = 1:nf
        f = fullfile(od, sprintf('s3_seg_v5_tdb2a_Y0_cl%s_%d.mat', fl{im}, seeds(is)));
        if ~exist(f, 'file')
            continue;
        end
        Z = load(f);
        o = Z.r.mis.mr(strcmp({Z.r.mis.mr.leg}, 'nm'));
        if isempty(o) || ~o.entered || isempty(o.S)
            continue;
        end
        j = find(strcmp(Z.r.bank, fl{im}), 1);
        k = find(o.S.env.t > o.t_entry - Z.r.t_loss);
        if isempty(k) || isempty(j)
            continue;
        end
        e2 = o.S.env;
        for a = 1:2
            kk = k(1);
            if a == 2
                [~, ia] = min(abs(e2.t(k) - (e2.t(k(1)) + 10)));
                kk = k(ia);
            end
            pl = e2.Pp(3*j + (1:3), kk);
            EB(is, im, 2*a - 1) = norm(e2.ev(2*j + (1:2), kk));
            EB(is, im, 2*a) = sqrt(CHI2_95*max(eig([pl(1) pl(2); pl(2) pl(3)])));
        end
        for q = 1:2
            for ic = 1:numel(CF)
                [D(is, im, q, ic), G(is, im, q, ic), gs] = stoprule(o.S.env, j, k, Wv(q), CHI2_95*CF(ic)^2, Inf);
                if ic == i1
                    GS(is, im, q) = gs;
                end
            end
        end
    end
end
S = D.*(1 - G);
S(isnan(G)) = NaN;
cl = {tab.cls};
fprintf('SD follow-up: (1) fine confidence grid; (2) danger at the stop vs at any moment (c = 1)\n');
for ic0 = 1:numel(cells)
    k = strcmp(cl, cells(ic0).wind);
    fprintf('\n%s: median |e| / own r95 [m] at the entry and at 10 s (c 1)\n', cells(ic0).wind);
    for im = 1:nf
        fprintf('  %-10s  entry %5.1f / %5.1f   10 s %5.1f / %5.1f\n', names{im}, nmed(EB(k, im, 1)), nmed(EB(k, im, 2)), ...
            nmed(EB(k, im, 3)), nmed(EB(k, im, 4)));
    end
    for q = 1:2
        fprintf('\n%s, W %d m\n  flyer      | danger any / at stop (c 1) %% | best mean S [m] (c) danger<=5 %% | <=10 %%\n', ...
            cells(ic0).wind, Wv(q));
        for im = 1:nf
            dg = arrayfun(@(c) nmean(G(k, im, q, c)), 1:numel(CF));
            ms = arrayfun(@(c) nmean(S(k, im, q, c)), 1:numel(CF));
            if all(isnan(dg))
                continue;
            end
            fprintf('  %-10s | %5.1f / %5.1f | %s | %s\n', names{im}, 100*dg(i1), 100*nmean(GS(k, im, q)), ...
                best(dg, ms, CF, 0.05), best(dg, ms, CF, 0.10));
        end
    end
end
end

function s = best(dg, ms, CF, lim)
ok = find(dg <= lim);
if isempty(ok)
    s = '  none        ';
else
    [b, ib] = max(ms(ok));
    s = sprintf('%5.0f (c %.2f)', b, CF(ok(ib)));
end
end

function [Ds, g, gs] = stoprule(e2, j, k, W, c2, tto)
% the flyer's own stop (or a timeout tto after the entry) and whether it was out of the corridor before it
Ds = NaN;
g = NaN;
gs = NaN;
t0 = e2.t(k(1));
for i = 1:numel(k)
    kk = k(i);
    ev = e2.ev(2*j + (1:2), kk);
    pl = e2.Pp(3*j + (1:3), kk);
    if any(isnan(ev)) || any(isnan(pl))
        g = 1;                      % its log ended (left the e_stop corridor) before it stopped
        gs = 1;
        Ds = e2.d(kk);
        return;
    end
    out = norm(ev) > W/2;
    if isfinite(tto)
        stop = e2.t(kk) - t0 >= tto;
    else
        stop = sqrt(c2*max(eig([pl(1) pl(2); pl(2) pl(3)]))) >= W/2;
    end
    if out
        g = 1;
        Ds = e2.d(kk);
        if stop
            gs = 1;
            return;
        end
        % in danger: keep going to its stop for D_stop (gs: out of the corridor at that stop)
        gs = 1;
        for i2 = i + 1:numel(k)
            k2 = k(i2);
            pl = e2.Pp(3*j + (1:3), k2);
            if any(isnan(pl))
                gs = 1;
                break;
            end
            Ds = e2.d(k2);
            gs = double(norm(e2.ev(2*j + (1:2), k2)) > W/2);
            if (isfinite(tto) && e2.t(k2) - t0 >= tto) || (~isfinite(tto) && ...
                    sqrt(c2*max(eig([pl(1) pl(2); pl(2) pl(3)]))) >= W/2)
                break;
            end
        end
        return;
    end
    if stop
        g = 0;
        gs = 0;
        Ds = e2.d(kk);
        return;
    end
end
g = 0;
gs = 0;
Ds = e2.d(k(end));
end

function m = nmed(x)
x = x(:);
x = x(~isnan(x));
m = NaN;
if ~isempty(x)
    m = median(x);
end
end

function m = nmean(x)
x = x(:);
x = x(~isnan(x));
m = NaN;
if ~isempty(x)
    m = mean(x);
end
end
