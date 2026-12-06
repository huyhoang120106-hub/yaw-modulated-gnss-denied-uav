function S = sd_summary(od)
%SD_SUMMARY Stage SD (analysis/staged/env/SD_criteria.md): farther and safer on the final pass, each flyer stopping
%   by its own 95 % position bound, from S3's files (and S3b's, s3d's where present); no new flight. Per flight and
%   W (20, 50 m): stop at the first 1 Hz sample from the entry with sqrt(CHI2_95 lambda_max(P)) >= W/2 (D_stop = the
%   distance d there, as L*; the last d if never); danger if |e| > W/2 at any sample up to the stop, or the log ends
%   (the flyer left the e_stop corridor) before it; safe distance S = D_stop, or 0 in danger. Timeout baseline: E0
%   stops T_to after the entry. Ours: E2, or E2 v2 if S3b PASSES (S3B_SUMMARY's rules). Rules (fixed before any
%   number): R1 ours' danger rate <= 10 % and below every competitor's in >= 5 of 6 (class, W) points; R2 ours' mean
%   S / best competitor's >= 1.10 and the paired HL shift's lower 95 % bound > 0 in >= 4 of 6 points.
if nargin < 1 || isempty(od)
    od = fullfile('results', 'env');
end
root = add_project_paths();
addpath(fullfile(root, 'checks'));
[conds, seeds, ~, cells] = s3_cells();
tab = conds(1).seg_table;
CHI2_95 = 5.991;                    % SOURCE: chi-square, 2 degrees of freedom, 95 % quantile
TTO = [5 30];                       % [s] SOURCE: PX4 EKF2_NOAID_TOUT default 5e6 us (src/modules/ekf2/module.yaml, PX4-Autopilot main b5f21ea);
                                    %     ArduPilot Copter FS_DR_TIMEOUT default 30 s (ArduCopter/Parameters.cpp, ardupilot master 3bcbc4c)
Wv = [20 50];
fl = {'e2', 'e2o', 'e0p', 'iaer', 'iaert', 'vb', 'vbt', 'e1hqw10', 'e1hd', 'e1h', 'e2d'};
names = {'E2', 'E2 v2', 'E0 (PX4)', 'IAE-R', 'IAE-R(s)', 'VB', 'VB(s)', 'E1h q x10', 'E1hd', 'E1h', 'E2 + drift corr.'};
cmp = 3:7;
nf = numel(fl);
ns = numel(seeds);
nt = numel(TTO);
D = NaN(ns, nf + nt, 2);            % D_stop
G = NaN(ns, nf + nt, 2);            % danger (0 / 1)
Mi = zeros(1, nf);
for is = 1:ns
    for im = 1:nf
        f = fullfile(od, sprintf('s3_seg_v5_tdb2a_Y0_cl%s_%d.mat', fl{im}, seeds(is)));
        if ~exist(f, 'file')
            Mi(im) = Mi(im) + 1;
            continue;
        end
        Z = load(f);
        o = Z.r.mis.mr(strcmp({Z.r.mis.mr.leg}, 'nm'));
        if isempty(o) || ~o.entered || isempty(o.S)
            continue;
        end
        j = find(strcmp(Z.r.bank, fl{im}), 1);
        e2 = o.S.env;
        k = find(e2.t > o.t_entry - Z.r.t_loss);
        if isempty(k)
            continue;
        end
        for q = 1:2
            [D(is, im, q), G(is, im, q)] = stoprule(e2, j, k, Wv(q), CHI2_95, Inf);
        end
        if strcmp(fl{im}, 'e0p')
            for it = 1:nt
                for q = 1:2
                    [D(is, nf + it, q), G(is, nf + it, q)] = stoprule(e2, j, k, Wv(q), CHI2_95, TTO(it));
                end
            end
        end
    end
end
SF = D.*(1 - G);                    % safe distance
SF(isnan(G)) = NaN;
io = 1;
s3b = 'not flown';
if Mi(2) == 0
    t3 = evalc('B = s3b_summary(od);');   %#ok<NASGU> S3b's own verdict decides whether E2 v2 is ours
    if B.g1 >= 2 && B.g2 >= 5
        io = 2;
        s3b = 'PASS';
    else
        s3b = 'FAIL';
    end
end
nm_all = [names, arrayfun(@(t) sprintf('E0 timeout %g s', t), TTO, 'UniformOutput', false)];
cl = {tab.cls};
fprintf('SD: farther and safer, each flyer stopping by its own 95 %% bound (final pass), seeds %d-%d\n', seeds(1), seeds(end));
fprintf('missing files per flyer (%s): %s\n', strjoin(names, ', '), mat2str(Mi));
fprintf('S3b %s -> ours: %s\n', s3b, names{io});
r1 = 0;
r2 = 0;
for ic = 1:numel(cells)
    k = strcmp(cl, cells(ic).wind);
    fprintf('\n%s (%d segments)\n', cells(ic).wind, sum(k));
    for q = 1:2
        fprintf('  W %d m: flyer | danger %% | median D_stop [m] | mean safe distance S [m]\n', Wv(q));
        for im = 1:nf + nt
            if im <= nf && Mi(im) == ns
                continue;
            end
            g = G(k, im, q);
            if all(isnan(g))
                continue;
            end
            fprintf('    %-17s | %5.1f | %5.0f | %5.0f\n', nm_all{im}, 100*nmean(g), nmed(D(k, im, q)), nmean(SF(k, im, q)));
        end
        dr = arrayfun(@(m) nmean(G(k, m, q)), cmp);
        d0 = nmean(G(k, io, q));
        ok1 = d0 <= 0.10 && all(d0 < dr);
        r1 = r1 + ok1;
        ms = arrayfun(@(m) nmean(SF(k, m, q)), cmp);
        [mb, ib] = max(ms);
        ib = cmp(ib);
        a = SF(k, io, q);
        b = SF(k, ib, q);
        kk = ~isnan(a) & ~isnan(b);
        hl = NaN;
        ci = [NaN NaN];
        if sum(kk) >= 5
            [~, ~, hl, ci] = wsr_hl(a(kk) - b(kk));
        end
        rat = nmean(a)/mb;
        ok2 = rat >= 1.10 && ci(1) > 0;
        r2 = r2 + ok2;
        fprintf('    -> ours (%s) danger %.1f %% vs competitors %s %%: R1 %s\n', names{io}, 100*d0, ...
            mat2str(round(1000*dr)/10), pf(ok1));
        fprintf('    -> ours / best (%s) mean S %.2f; HL shift %.0f m [%.0f, %.0f] (%d): R2 %s\n', names{ib}, rat, ...
            hl, ci(1), ci(2), sum(kk), pf(ok2));
    end
end
fprintf('\nRules (SD_criteria.md): R1 safer in %d of 6 points (>= 5): %s\n', r1, pf(r1 >= 5));
fprintf('R2 farther safely in %d of 6 points (>= 4): %s\n', r2, pf(r2 >= 4));
fprintf('SD %s\n', pf(r1 >= 5 && r2 >= 4));
% Logged, not judged (SD_criteria.md, added before any number): every flyer may scale its own bound by c (c > 1 less
% confident, c < 1 more); per flyer the largest mean safe distance over the c whose danger rate is <= 5 %. In-sample
% (c chosen on the same segments): a fair-chance comparison, not a claim; S4 chooses c on calibration segments.
CF = [0.5 0.75 1 1.5 2 3 4];        % CHECK: the bound scales swept
iq = [1 2 3:7 8];                   % ours (E2, E2 v2), the competitors, E1h q x10
DS = NaN(ns, nf, 2, numel(CF));
GS = DS;
for is = 1:ns
    for im = iq
        f = fullfile(od, sprintf('s3_seg_v5_tdb2a_Y0_cl%s_%d.mat', fl{im}, seeds(is)));
        if Mi(im) == ns || ~exist(f, 'file')
            continue;
        end
        Z = load(f);
        o = Z.r.mis.mr(strcmp({Z.r.mis.mr.leg}, 'nm'));
        if isempty(o) || ~o.entered || isempty(o.S)
            continue;
        end
        j = find(strcmp(Z.r.bank, fl{im}), 1);
        k = find(o.S.env.t > o.t_entry - Z.r.t_loss);
        if isempty(k)
            continue;
        end
        for q = 1:2
            for ic = 1:numel(CF)
                [DS(is, im, q, ic), GS(is, im, q, ic)] = stoprule(o.S.env, j, k, Wv(q), CHI2_95*CF(ic)^2, Inf);
            end
        end
    end
end
SS = DS.*(1 - GS);
SS(isnan(GS)) = NaN;
fprintf('\n[logged] each flyer scaling its own bound by c = %s: the largest mean safe distance with danger <= 5 %% (its c)\n', ...
    mat2str(CF));
for ic0 = 1:numel(cells)
    k = strcmp(cl, cells(ic0).wind);
    for q = 1:2
        fprintf('  %s, W %d:', cells(ic0).wind, Wv(q));
        for im = iq
            if Mi(im) == ns
                continue;
            end
            dg = arrayfun(@(c) nmean(GS(k, im, q, c)), 1:numel(CF));
            ms = arrayfun(@(c) nmean(SS(k, im, q, c)), 1:numel(CF));
            ok = find(dg <= 0.05);
            if isempty(ok)
                fprintf('  %s none;', names{im});
            else
                [b, ib] = max(ms(ok));
                fprintf('  %s %.0f m (c %g);', names{im}, b, CF(ok(ib)));
            end
        end
        fprintf('\n');
    end
end
S = struct('D', D, 'danger', G, 'safe', SF, 'names', {nm_all}, 'ours', io, 'r1', r1, 'r2', r2, 'cf', CF, ...
    'Dc', DS, 'dangerc', GS);
end

function [Ds, g] = stoprule(e2, j, k, W, c2, tto)
% the flyer's own stop (or a timeout tto after the entry) and whether it was out of the corridor before it
Ds = NaN;
g = NaN;
t0 = e2.t(k(1));
for i = 1:numel(k)
    kk = k(i);
    ev = e2.ev(2*j + (1:2), kk);
    pl = e2.Pp(3*j + (1:3), kk);
    if any(isnan(ev)) || any(isnan(pl))
        g = 1;                      % its log ended (left the e_stop corridor) before it stopped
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
            return;
        end
        % in danger: keep going to its stop for D_stop
        for i2 = i + 1:numel(k)
            k2 = k(i2);
            pl = e2.Pp(3*j + (1:3), k2);
            if any(isnan(pl))
                break;
            end
            Ds = e2.d(k2);
            if (isfinite(tto) && e2.t(k2) - t0 >= tto) || (~isfinite(tto) && ...
                    sqrt(c2*max(eig([pl(1) pl(2); pl(2) pl(3)]))) >= W/2)
                break;
            end
        end
        return;
    end
    if stop
        g = 0;
        Ds = e2.d(kk);
        return;
    end
end
g = 0;
Ds = e2.d(k(end));
end

function s = pf(b)
s = 'FAIL';
if b
    s = 'PASS';
end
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
