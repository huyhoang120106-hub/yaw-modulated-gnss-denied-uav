function n = ap_export(od, fout, Wv, dref, prefix)
%AP_EXPORT Stage AP (analysis/staged/env/AP_criteria.md): one row per (segment, flyer) of S3's / S3b's final passes,
%   for the safe-distance predictor in Python (experiments/ml/ap_predict.py). No flight.
%   Features: only what the flyer itself knows at the final pass's loss (its own estimates; no truth):
%     r95_0          its own 95 % position bound at the entry, sqrt(5.991 lambda_max(P)) [m]
%     kd1, kd2       its drag-scale estimates at the entry
%     cal_c1, cal_c2, cal_sig1, cal_sig2, cal_rmse1, cal_rmse2   its drag calibration after the return (E1G_DRAGFIT):
%                    coefficients, relative uncertainty, fit residual
%     cal_wal, cal_wcr   its mean wind estimate over the calibration window (cal.w), along / across the final
%                    pass's course (+x) [m/s]
%     dn1, dn2, ram1, ram2   its accelerometer noise estimate and the R it used at the first loss
%     gq, gtau       its gust process noise per step and time constant at the first loss
%     akf_r1..akf_r3, akf_g1, akf_g2   IAE / VB: their adapted noise at the first loss (NaN for the others)
%     law_sig, law_T, law_q, law_sn   E2 / E2 v2: the wind law at the final entry (NaN for the others)
%   Labels and evaluation columns (truth; never features):
%     L20, L50, cen20, cen50   L*_W (distance from the entry until the true error first exceeds W/2; the pass's end
%                    if never: censored), as S3B_SUMMARY
%     ds20_<i>, dg20_<i>, ds50_<i>, dg50_<i>   the own-bound stop distance and danger (as SD_SUMMARY's rule) with
%                    the bound scaled by c_i, c = 0.5:0.1:4 (the calibrated own-bound baseline)
%     nees60         position NEES 60 s after the final entry (OC_NEES; rho(60) = median / 1.386), stage KS
%   Plus seed, flyer, class, vibration group (reporting only).
%   Wv (optional, default [20 50]) [m]: the corridor widths exported (stage LH: [20 50 100 200]).
%   dref (optional): 'p0' (default) distances from the first-loss point (env.d, every log has it); 'entry' from
%   the final entry (env.pt, logs from commit d032528 on; a row without it is an error). Column dref: 0 / 1.
if nargin < 1 || isempty(od)
    od = fullfile('results', 'env');
end
if nargin < 2 || isempty(fout)
    fout = fullfile('results', 'env', 'ap_features.csv');
end
if nargin < 3 || isempty(Wv)
    Wv = [20 50];
end
if nargin < 4 || isempty(dref)
    dref = 'p0';                    % review: one distance reference for every row (old logs have no env.pt)
end
assert(any(strcmp(dref, {'p0', 'entry'})), 'ap_export:dref', 'dref must be ''p0'' or ''entry''');
if nargin < 5 || isempty(prefix)
    prefix = 's3';                  % the run set's file prefix (stage RN: 'rn')
end
root = add_project_paths();
addpath(fullfile(root, 'checks'));
[conds, seeds] = s3_cells();
tab = conds(1).seg_table;
fl = {'e2o', 'e2', 'e0p', 'iaer', 'iaert', 'vb', 'vbt', 'e2s', 'e2r', 'e2oi', 'e2of', 'e2od', 'e2ow', 'e2m', 'e2c', 'e2cf', 'e2oy', 'e2k1', 'e2k4', 'e2k8', 'e2b1', 'e2b2', 'e2b8', 'e2bc', 'e2cm', 'e2c60', 'e2cm20', 'e0cm'};   % e2cm* / e2c60 (RN rev. 3), e2b* (BR), e2k* (KS), e2cf / e2oy (YD), e2s (V3), e2r (V4), e2oi / e2of (OB), e2od / e2ow (OS), e2m (DM), e2c (YC): read where present
CHI2_95 = 5.991;                    % SOURCE: chi-square, 2 degrees of freedom, 95 % quantile
CF = 0.5:0.1:4;                     % CHECK: the own-bound scales exported
fid = fopen(fout, 'w');
assert(fid > 0, 'ap_export:file', 'cannot write %s', fout);
hd = {'seed', 'flyer', 'cls', 'vib', 'r95_0', 'kd1', 'kd2', 'cal_c1', 'cal_c2', 'cal_sig1', 'cal_sig2', 'cal_rmse1', ...
    'cal_rmse2', 'cal_wal', 'cal_wcr', 'dn1', 'dn2', 'ram1', 'ram2', 'gq', 'gtau', 'akf_r1', 'akf_r2', 'akf_r3', ...
    'akf_g1', 'akf_g2', 'law_sig', 'law_T', 'law_q', 'law_sn'};
hd = [hd, arrayfun(@(w) sprintf('L%d', w), Wv, 'UniformOutput', false), ...
    arrayfun(@(w) sprintf('cen%d', w), Wv, 'UniformOutput', false)];
for q = 1:numel(Wv)
    for ic = 1:numel(CF)
        hd{end + 1} = sprintf('ds%d_%d', Wv(q), ic); %#ok<AGROW>
        hd{end + 1} = sprintf('dg%d_%d', Wv(q), ic); %#ok<AGROW>
    end
end
hd{end + 1} = 'nees60';
hd{end + 1} = 'dref';
fprintf(fid, '%s\n', strjoin(hd, ','));
n = 0;
for is = 1:numel(seeds)
    for im = 1:numel(fl)
        f = fullfile(od, sprintf('%s_seg_v5_tdb2a_Y0_cl%s_%d.mat', prefix, fl{im}, seeds(is)));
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
        if isempty(k)
            continue;
        end
        k0 = k(1);
        pl = e.Pp(3*j + (1:3), k0);
        r95 = sqrt(CHI2_95*max(eig([pl(1) pl(2); pl(2) pl(3)])));
        kd = e.kd(2*j + (1:2), k0);
        c = e.e1cal;
        cal = NaN(1, 8);
        if ~isempty(c) && isfield(c, 'ok') && c.ok
            cc = c.c(:);
            if numel(cc) ~= 2
                cc = [NaN; NaN];            % the mixed form (2 x 2) is not used by these flyers
            end
            u = [1; 0];                     % the final pass's course: +x (north), the GNSS zone is x < s_e (NM)
            rm = c.rmse_hold(:).';
            cal = [cc.', c.sig_rel(:).', rm(1:2), u.'*c.w(:), [-u(2), u(1)]*c.w(:)];   % rmse of L and Q only (E1G_DRAGFIT_SM adds M)
        end
        ak = NaN(1, 5);
        if isfield(e, 'akf') && ~isempty(e.akf)
            ak = [e.akf.R_am(:).', e.akf.R_g(:).'];
            ak = [ak, NaN(1, 5 - numel(ak))];
            ak = ak(1:5);
        end
        lw = NaN(1, 4);
        if isfield(e, 'e2law') && ~isempty(e.e2law)
            lw = [e.e2law.sig, e.e2law.T, e.e2law.q, e.e2law.sn];
        end
        dk = dentry(e, k, o.t_entry - Z.r.t_loss, dref);
        [L, cn] = lfin(e, k, j, Wv, dk);
        row = [r95, kd(:).', cal, e.dn0(:).', e.ram0(:).', e.gust0(:).', ak, lw, L, cn];
        st = NaN(1, 2*numel(Wv)*numel(CF));
        i2 = 0;
        for q = 1:numel(Wv)
            for ic = 1:numel(CF)
                [ds, dg] = stoprule(e, j, k, Wv(q), CHI2_95*CF(ic)^2, dk);
                st(i2 + (1:2)) = [ds, dg];
                i2 = i2 + 2;
            end
        end
        fprintf(fid, '%d,%s,%s,%s', seeds(is), fl{im}, tab(is).cls, tab(is).vib);
        qn = oc_nees(e, j, o.t_entry - Z.r.t_loss, 60);
        fprintf(fid, ',%.6g', [row, st, qn.nees, strcmp(dref, 'entry')]);
        fprintf(fid, '\n');
        n = n + 1;
    end
end
fclose(fid);
fprintf('AP export: %d rows (segment x flyer) to %s\n', n, fout);
end

function dk = dentry(e, k, te, dref)
% the distance reference of every row (review): 'p0' the distance from the first-loss point (env.d); 'entry' from
% the final entry, the true position logged per sample (env.pt), measured from the last sample at or before it
if strcmp(dref, 'entry')
    assert(isfield(e, 'pt') && size(e.pt, 2) == numel(e.t), 'ap_export:dref', 'dref ''entry'' needs env.pt in every log');
    k0 = find(e.t <= te, 1, 'last');
    if isempty(k0)
        k0 = k(1);
    end
    dk = sqrt(sum((e.pt(:, k) - e.pt(:, k0)).^2, 1));
else
    dk = e.d(k);
end
end

function [L, c] = lfin(e, k, j, Wv, dk)
L = NaN(1, numel(Wv));
c = NaN(1, numel(Wv));
for q = 1:numel(Wv)
    kk = find(e.e(j + 1, k) > Wv(q)/2, 1);
    if isempty(kk)
        L(q) = dk(end);
        c(q) = 1;
    else
        L(q) = dk(kk);
        c(q) = 0;
    end
end
end

function [Ds, g] = stoprule(e2, j, k, W, c2, dk)
% as SD_SUMMARY's STOPRULE without the timeout: the first sample with sqrt(c2 lambda_max(P)) >= W/2; danger if the
% true error exceeded W/2 at or before it, or the log ended first
Ds = NaN;
g = NaN;
for i = 1:numel(k)
    kk = k(i);
    ev = e2.ev(2*j + (1:2), kk);
    pl = e2.Pp(3*j + (1:3), kk);
    if any(isnan(ev)) || any(isnan(pl))
        g = 1;
        Ds = dk(i);
        return;
    end
    out = norm(ev) > W/2;
    stop = sqrt(c2*max(eig([pl(1) pl(2); pl(2) pl(3)]))) >= W/2;
    if out
        g = 1;
        Ds = dk(i);
        if stop
            return;
        end
        for i2 = i + 1:numel(k)
            k2 = k(i2);
            pl = e2.Pp(3*j + (1:3), k2);
            if any(isnan(pl))
                break;
            end
            Ds = dk(i2);
            if sqrt(c2*max(eig([pl(1) pl(2); pl(2) pl(3)]))) >= W/2
                break;
            end
        end
        return;
    end
    if stop
        g = 0;
        Ds = dk(i);
        return;
    end
end
g = 0;
Ds = dk(end);
end
