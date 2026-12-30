function s3b_diag(od)
%S3B_DIAG Stage S3b, diagnosis (analysis/staged/env/S3b.md): WHY E2 v2's rho differs from E2's. rho ~ e'P^-1 e, so
%   per class and tau (30, 60, 120 s after the entry) it prints, paired per segment, the median ratio E2 v2 / E2 of
%   the true error |e| and of the filter's own sqrt(trace P): a lower rho from smaller errors and one from larger
%   covariances are told apart. Also the paired median ratios of the laws at the entry (sigma, T, q, s_n) and the
%   same for E1h q x10 / E2. Reads S3's and S3b's files; no flights.
if nargin < 1 || isempty(od)
    od = fullfile('results', 'env');
end
root = add_project_paths();
addpath(fullfile(root, 'checks'));
[conds, seeds, ~, cells] = s3_cells();
tab = conds(1).seg_table;
fl = {'e2', 'e2o', 'e1hqw10'};
taus = [30 60 120];
ns = numel(seeds);
E = NaN(ns, 3, 3);
P = NaN(ns, 3, 3);
law = NaN(ns, 4, 2);
for is = 1:ns
    for im = 1:3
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
        q = oc_nees(o.S.env, j, o.t_entry - Z.r.t_loss, taus);
        E(is, im, :) = q.e;
        P(is, im, :) = q.s;
        if im <= 2 && isfield(o.S.env, 'e2law') && ~isempty(o.S.env.e2law)
            l = o.S.env.e2law;
            law(is, :, im) = [l.sig, l.T, l.q, l.sn];
        end
    end
end
cl = {tab.cls};
fprintf('S3b diagnosis: paired median ratios per segment (n = segments with both)\n');
for ic = 1:numel(cells)
    k = strcmp(cl, cells(ic).wind);
    fprintf('\n%s\n', cells(ic).wind);
    for b = [2 3]
        fprintf('  %s / E2:  |e| at 30/60/120 s %s;  sqrt(trace P) %s\n', ...
            ifelse(b == 2, 'E2 v2', 'E1h q x10'), rstr(E(k, b, :)./E(k, 1, :)), rstr(P(k, b, :)./P(k, 1, :)));
    end
    fprintf('  medians [m] |e| 60 s: E2 %.1f, E2 v2 %.1f, q x10 %.1f;  sqrt(trace P) 60 s: E2 %.1f, E2 v2 %.1f, q x10 %.1f\n', ...
        nmed(E(k, 1, 2)), nmed(E(k, 2, 2)), nmed(E(k, 3, 2)), nmed(P(k, 1, 2)), nmed(P(k, 2, 2)), nmed(P(k, 3, 2)));
    r = law(k, :, 2)./law(k, :, 1);
    fprintf('  law E2 v2 / E2 (paired median): sigma %.2f, T %.2f, q %.2f;  share of segments with q higher: %.2f (n %d)\n', ...
        nmed(r(:, 1)), nmed(r(:, 2)), nmed(r(:, 3)), nmean(gt1(r(:, 3))), sum(~isnan(r(:, 3))));
end
end

function y = gt1(x)
x = x(~isnan(x));
y = double(x > 1);
if isempty(y)
    y = NaN;
end
end

function s = rstr(x)
x = reshape(x, [], 3);
s = sprintf('%.2f / %.2f / %.2f (n %d)', nmed(x(:, 1)), nmed(x(:, 2)), nmed(x(:, 3)), sum(~isnan(x(:, 2))));
end

function y = ifelse(c, a, b)
if c
    y = a;
else
    y = b;
end
end

function m = nmed(x)
x = x(:);
x = x(~isnan(x) & isfinite(x));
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
