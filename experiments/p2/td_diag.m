function td_diag(od)
%TD_DIAG Stage TD (analysis/staged/env/TD_criteria.md; diagnosis, no flight): is E2 v2's bad tail (its lowest 10 %
%   of L*, mostly strong wind) caused by its state at the final-pass loss (fixable) or by the wind after it?
%   Per W (20, 50 m), on E2 v2's 15 lowest-L* segments and on all 150: L* of E2 v2, O-init (OB), VB(s), IAE-R(s);
%   the drift rate in the first 10 s after the entry (|e(10 s)| - |e(0)|)/10 [m/s], a proxy of the velocity and wind
%   error at the loss. Reads S3's, S3b's and OB's files.
if nargin < 1 || isempty(od)
    od = fullfile('results', 'env');
end
root = add_project_paths();
addpath(fullfile(root, 'checks'));
[conds, seeds] = s3_cells();
tab = conds(1).seg_table;
fl = {'e2o', 'e2oi', 'vbt', 'iaert'};
nm = {'E2 v2', 'O-init', 'VB(s)', 'IAE-R(s)'};
Wv = [20 50];
ns = numel(seeds);
L = NaN(ns, numel(fl), 2);
R = NaN(ns, numel(fl));
for is = 1:ns
    for im = 1:numel(fl)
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
        e = o.S.env;
        k = find(e.t > o.t_entry - Z.r.t_loss);
        if numel(k) < 11
            continue;
        end
        ee = e.e(j + 1, k);
        for q = 1:2
            kk = find(ee > Wv(q)/2, 1);
            if isempty(kk)
                L(is, im, q) = e.d(k(end));
            else
                L(is, im, q) = e.d(k(kk));
            end
        end
        R(is, im) = (ee(11) - ee(1))/(e.t(k(11)) - e.t(k(1)));
    end
end
cl = {tab.cls};
vb = {tab.vib};
for q = 1:2
    x = L(:, 1, q);
    [~, ix] = sort(x);
    ix = ix(~isnan(x(ix)));
    w = ix(1:min(15, numel(ix)));
    fprintf('\nW %d: E2 v2''s 15 lowest-L* segments (seed, class, vibration | L* [m] %s | 10 s drift rate [m/s] %s)\n', ...
        Wv(q), strjoin(nm, ' / '), strjoin(nm, ' / '));
    for i = w(:).'
        fprintf('  %d %-8s %-5s | %5.0f %5.0f %5.0f %5.0f | %5.2f %5.2f %5.2f %5.2f\n', seeds(i), cl{i}, vb{i}, ...
            L(i, :, q), R(i, :));
    end
    r1 = nmed(L(w, 2, q)./L(w, 1, q));
    r2 = nmed(L(:, 2, q)./L(:, 1, q));
    fprintf('  median O-init / E2 v2: worst 15 %.2f, all %.2f\n', r1, r2);
    fprintf('  median 10 s drift rate E2 v2: worst 15 %.2f, all %.2f m/s; VB(s): worst 15 %.2f, all %.2f m/s\n', ...
        nmed(R(w, 1)), nmed(R(:, 1)), nmed(R(w, 3)), nmed(R(:, 3)));
    if r1 >= 1.5 && nmed(R(w, 1)) >= 2*nmed(R(:, 1))
        v = 'STATE AT THE LOSS (fixable by the estimator)';
    elseif r1 < 1.2
        v = 'WIND AFTER THE LOSS (not fixable by the estimator)';
    else
        v = 'MIXED / UNRESOLVED';
    end
    fprintf('  TD label (TD_criteria.md): %s\n', v);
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
