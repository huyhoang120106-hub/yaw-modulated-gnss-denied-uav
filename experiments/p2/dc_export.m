function n = dc_export(od, fout, fl)
%DC_EXPORT Stage DC (analysis/staged/env/OS.md, next): E2 v2's drag calibration against the truth drag law, per S3
%   segment (no flight). One row per segment: seed, class, the calibration's form and coefficients (per unit mass), its
%   relative uncertainty and holdout residual, the truth D1, D2 (diagonal) and mass, and the ratio calibrated / true
%   drag per unit mass along body x and y at airspeeds 3, 5, 8, 12 m/s. Truth for the diagnosis only.
if nargin < 1 || isempty(od)
    od = fullfile('results', 'env');
end
if nargin < 2 || isempty(fout)
    fout = fullfile('results', 'env', 'dc_drag.csv');
end
if nargin < 3 || isempty(fl)
    fl = 'e2o';                     % dc_export([], [], 'e2m'): the DM flyer
end
add_project_paths();
[conds, seeds] = s3_cells();
tab = conds(1).seg_table;
V = [3 5 8 12];
fid = fopen(fout, 'w');
fprintf(fid, 'seed,cls,form,c1,c2,c3,c4,sig1,sig2,rmseL,rmseQ,rmseM,tD1x,tD1y,tD2x,tD2y,m');
for v = V
    fprintf(fid, ',rx%d,ry%d', v, v);
end
fprintf(fid, '\n');
n = 0;
for is = 1:numel(seeds)
    f = fullfile(od, sprintf('s3_seg_v5_tdb2a_Y0_cl%s_%d.mat', fl, seeds(is)));
    if ~exist(f, 'file')
        continue;
    end
    Z = load(f);
    o = Z.r.mis.mr(strcmp({Z.r.mis.mr.leg}, 'nm'));
    if isempty(o) || isempty(o.S) || isempty(o.S.env.e1cal) || ~o.S.env.e1cal.ok
        continue;
    end
    c = o.S.env.e1cal;
    P = Z.r.params;
    D1 = diag(P.truth_D1);
    D2 = diag(P.truth_D2);
    m = P.m_truth;
    cc = NaN(4, 1);
    cc(1:numel(c.c)) = c.c(:);
    r = zeros(1, 2*numel(V));
    for iv = 1:numel(V)
        v = V(iv);
        tr = (D1(1:2)*v + D2(1:2)*v^2)/m;
        switch c.form
            case 'Q'
                es = c.c(:)*v^2;
            case 'L'
                es = c.c(:)*v;
            otherwise
                es = c.c(:, 1)*v + c.c(:, 2)*v^2;
        end
        r(2*iv - 1:2*iv) = (es(1:2)./tr(1:2)).';
    end
    fprintf(fid, '%d,%s,%s', seeds(is), tab(is).cls, c.form);
    rmh = NaN(1, 3);
    rmh(1:numel(c.rmse_hold)) = c.rmse_hold(:).';
    fprintf(fid, ',%.6g', [cc.', c.sig_rel(:).', rmh, D1(1:2).', D2(1:2).', m, r]);
    fprintf(fid, '\n');
    n = n + 1;
end
fclose(fid);
fprintf('DC export: %d segments to %s\n', n, fout);
end
