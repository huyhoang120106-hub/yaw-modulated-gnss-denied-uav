function n = cf_refit(fin, fout, variants)
%CF_REFIT Stage CF (analysis/staged/env/CF_criteria.md): re-run E1G_DRAGFIT_SM on every flight's own calibration
%   data (CF_EXPORT's dump) under each variant; one CSV row per segment and variant: seed, cls, variant, form,
%   rx5, ry5, rx8, ry8 (calibrated / true effective drag), sx, sy (claimed sig_rel), ok. Read by cf_eval.py.
%   fin: default results/env/cf_dump.mat; fout: default results/env/cf_refit.csv; variants: cell of ids
%   (default all of CF_VARIANTS).
if nargin < 1 || isempty(fin)
    fin = fullfile('results', 'env', 'cf_dump.mat');
end
if nargin < 2 || isempty(fout)
    fout = fullfile('results', 'env', 'cf_refit.csv');
end
root = add_project_paths();
addpath(fullfile(root, 'experiments', 'wpr'));   % WPR_PARAMS (as the tests)
p = params_default();
g0 = e1g_params(p, wpr_params(p));
V = cf_variants(g0);
if nargin < 3 || isempty(variants)
    variants = fieldnames(V);
end
S = load(fin);
D = S.D;
fid = fopen(fout, 'w');
fprintf(fid, 'seed,cls,variant,form,rx5,ry5,rx8,ry8,sx,sy,ok\n');
n = 0;
for i = 1:numel(D)
    d = D(i).dat;
    for iv = 1:numel(variants)
        g = V.(variants{iv});
        c = e1g_dragfit_sm(d.U, d.P, d.A, g, d.law, d.Tc, mean(d.W, 2), d.sa);
        r = NaN(1, 4);
        if c.ok
            r = [ratio(c, D(i).truth, 5), ratio(c, D(i).truth, 8)];
        end
        fprintf(fid, '%d,%s,%s,%s,%.6g,%.6g,%.6g,%.6g,%.6g,%.6g,%d\n', D(i).seed, D(i).cls, variants{iv}, c.form, r, ...
            c.sig_rel(1), c.sig_rel(2), c.ok);
        n = n + 1;
    end
end
fclose(fid);
fprintf('CF refit: %d rows to %s\n', n, fout);
end

function r = ratio(c, tr, v)
% calibrated / true effective drag acceleration per axis at airspeed v (as DC_EXPORT)
t = (tr.D1(:)*v + tr.D2(:)*v^2)/tr.m;
switch c.form
    case 'Q'
        e = c.c(:)*v^2;
    case 'L'
        e = c.c(:)*v;
    otherwise
        e = c.c(:, 1)*v + c.c(:, 2)*v^2;
end
r = (e(1:2)./t(1:2)).';
end
