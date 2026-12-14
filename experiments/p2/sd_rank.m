function R = sd_rank(od)
%SD_RANK Stage SD, check of hypothesis He (analysis/staged/env/SD_rank_criteria.md, written before it is run): does
%   a flyer's own bound pick out the flights with the larger true errors? Per flyer and class, the Spearman rank
%   correlation, across the segments, between the own 95 % bound r95 = sqrt(5.991 lambda_max(P)) and the true error
%   |e| at 10 s and at 30 s after the final-pass entry (the 1 Hz sample nearest). No flights; reads S3's and S3b's
%   files. Rule (fixed before): A goes on iff the best of IAE-R, IAE-R(s), VB, VB(s) exceeds E2 v2 by >= 0.10 at
%   10 s in >= 2 of the 3 classes.
if nargin < 1 || isempty(od)
    od = fullfile('results', 'env');
end
root = add_project_paths();
addpath(fullfile(root, 'checks'));
[conds, seeds, ~, cells] = s3_cells();
tab = conds(1).seg_table;
CHI2_95 = 5.991;                    % SOURCE: chi-square, 2 degrees of freedom, 95 % quantile
taus = [10 30];                     % [s] CHECK: SD_rank_criteria.md
fl = {'e2o', 'e2', 'iaer', 'iaert', 'vb', 'vbt', 'e0p', 'e1hqw10', 'e1hd'};
names = {'E2 v2', 'E2', 'IAE-R', 'IAE-R(s)', 'VB', 'VB(s)', 'E0 (PX4)', 'E1h q x10', 'E1hd'};
cmp = 3:6;
nf = numel(fl);
ns = numel(seeds);
E = NaN(ns, nf, 2);
B = NaN(ns, nf, 2);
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
        e2 = o.S.env;
        k = find(e2.t > o.t_entry - Z.r.t_loss);
        if isempty(k) || isempty(j)
            continue;
        end
        for a = 1:2
            [dmin, ia] = min(abs(e2.t(k) - (e2.t(k(1)) + taus(a))));
            if dmin > 0.5
                continue;
            end
            kk = k(ia);
            ev = e2.ev(2*j + (1:2), kk);
            pl = e2.Pp(3*j + (1:3), kk);
            if any(isnan(ev)) || any(isnan(pl))
                continue;
            end
            E(is, im, a) = norm(ev);
            B(is, im, a) = sqrt(CHI2_95*max(eig([pl(1) pl(2); pl(2) pl(3)])));
        end
    end
end
cl = {tab.cls};
R = NaN(numel(cells), nf, 2);
fprintf('SD rank check: Spearman correlation between own bound and true error across segments\n');
fprintf('  class      tau | %s\n', strjoin(cellfun(@(s) sprintf('%9s', s), names, 'UniformOutput', false), ' '));
win = 0;
for ic = 1:numel(cells)
    k = strcmp(cl, cells(ic).wind);
    for a = 1:2
        for im = 1:nf
            R(ic, im, a) = spear(B(k, im, a), E(k, im, a));
        end
        fprintf('  %-9s %3d s | %s\n', cells(ic).wind, taus(a), strjoin(arrayfun(@(v) sprintf('%9.2f', v), ...
            R(ic, :, a), 'UniformOutput', false), ' '));
    end
    d = max(R(ic, cmp, 1)) - R(ic, 1, 1);
    win = win + (d >= 0.10);
    fprintf('  %-9s: best competitor - E2 v2 at 10 s = %.2f\n', cells(ic).wind, d);
end
fprintf('\nRule (SD_rank_criteria.md): competitor ahead by >= 0.10 at 10 s in %d of 3 classes (>= 2): A %s\n', win, ...
    ifelse(win >= 2, 'GOES ON', 'IS DROPPED'));
end

function r = spear(x, y)
k = ~isnan(x) & ~isnan(y);
r = NaN;
if sum(k) < 10
    return;
end
a = rnk(x(k));
b = rnk(y(k));
a = a - mean(a);
b = b - mean(b);
r = (a.'*b)/sqrt((a.'*a)*(b.'*b));
end

function r = rnk(x)
x = x(:);
[s, o] = sort(x);
r = zeros(size(x));
i = 1;
n = numel(x);
while i <= n
    j = i;
    while j < n && s(j + 1) == s(i)
        j = j + 1;
    end
    r(o(i:j)) = (i + j)/2;          % ties: the mean rank
    i = j + 1;
end
end

function y = ifelse(c, a, b)
if c
    y = a;
else
    y = b;
end
end
