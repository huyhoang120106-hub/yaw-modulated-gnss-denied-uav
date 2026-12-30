function n = p3n_export(od, fout, Wv, prefix, dref, flyers, wh, segset, corr)
%P3N_EXPORT One row per (segment, flyer) of the 3D final passes for the safe-distance predictor (ticket T-L; S5_design.md
%   Section 6): AP_EXPORT's columns in its order (seed ... nees60, dref; 30 + 2 |Wv| + 2 |Wv| |CF| + 2 names), then the 3D
%   columns alt_err (median |D error| after the entry [m]), nees3_60 (3-DoF NEES 60 s after the entry), frac_sat, frac_clamp
%   (share of controller steps with the tilt command saturated / a rotor clamped), law_v_sig, law_v_T, law_v_q (the vertical
%   wind law at the entry, NaN until the vertical E2 law exists: question Q1), akf_b, akf_g3 (an akf3 flyer's baro R and GNSS row 3 R,
%   NaN for the others; ap_export's 5 akf columns keep R_am (3) and R_g (1, 2)), cal_ok (the calibration fit's ok flag, 1 / 0, NaN for a
%   flyer without a calibration: bug L13).
%   n = P3N_EXPORT(od, fout, Wv, prefix, dref, flyers): files od/<prefix>_<flyer>_<seed>.mat (variable r, P3N_RESULT) for
%   the seeds of data/s3_segments.csv; Wv default [20 50]; dref 'p0' (default) | 'entry'; flyers default {'e3x0'}.
%   Features are only what the flyer knows at the final entry (its own estimates); L, cen, ds, dg, nees60 are labels.
%   wh (default false): true appends wh_n, wh_e AFTER cal_ok (no column moves) = the MEAN of the flyer's own wind estimate env.wind_hat(1:2, .) [N, E, m/s]
%   over the samples in the last xp.wh_win s up to the entry (e.t in (te - wh_win, te]); NaN when there is none or the log has no wind_hat (tag dg2).
%   segset (default 's3'): the wind set whose segment table names the seeds and classes, 's3' = data/s3_segments.csv, 's7' = data/s7 (P3N_SEG_SET; 's8' is refused without data/s8/RELEASED).
%   corr (default false): true counts a flight whose true position left the corridor as lost (stage SPEED, P3N_EXPORT_EVAL xp.corr).
%   Flyer-side estimates only: env.tilt (truth) is never read here.
%   The helpers are P3N_EXPORT_EVAL (copies of AP_EXPORT's local functions). No flight.
xp = p3n_export_params();
if nargin >= 9 && corr
    xp.corr = true;                         % stage SPEED: leaving the corridor counts as lost (P3N_EXPORT_EVAL)
end
if nargin < 1 || isempty(od)
    od = fullfile('results', 'p3n');
end
if nargin < 2 || isempty(fout)
    fout = fullfile(od, 'p3n_features.csv');
end
if nargin < 3 || isempty(Wv)
    Wv = xp.Wv;
end
if nargin < 4 || isempty(prefix)
    prefix = 'p3n';
end
if nargin < 5 || isempty(dref)
    dref = 'p0';
end
if nargin < 6 || isempty(flyers)
    flyers = {'e3x0'};
end
if nargin < 7 || isempty(wh)
    wh = false;
end
if nargin < 8 || isempty(segset)
    segset = 's3';
end
assert(any(strcmp(dref, {'p0', 'entry'})), 'p3n_export:dref', 'dref must be ''p0'' or ''entry''');
root = fileparts(fileparts(fileparts(mfilename('fullpath'))));
if strcmp(segset, 's3')
    tab = p3n_seg_table(fullfile(root, 'data', 's3_segments.csv'));
else
    Sg = p3n_seg_set(segset, root);        % refuses an unknown set and an unreleased one (s8) before any file is read
    tab = Sg.tab;
end
CF = xp.CF;
fid = fopen(fout, 'w');
assert(fid > 0, 'p3n_export:file', 'cannot write %s', fout);
hd = {'seed', 'flyer', 'cls', 'vib', 'r95_0', 'kd1', 'kd2', 'cal_c1', 'cal_c2', 'cal_sig1', 'cal_sig2', 'cal_rmse1', ...
    'cal_rmse2', 'cal_wal', 'cal_wcr', 'dn1', 'dn2', 'ram1', 'ram2', 'gq', 'gtau', 'akf_r1', 'akf_r2', 'akf_r3', ...
    'akf_g1', 'akf_g2', 'law_sig', 'law_T', 'law_q', 'law_sn'};
assert(numel(hd) == xp.n_head, 'p3n_export:header', 'the leading header must have %d names', xp.n_head);
hd = [hd, arrayfun(@(w) sprintf('L%d', w), Wv, 'UniformOutput', false), ...
    arrayfun(@(w) sprintf('cen%d', w), Wv, 'UniformOutput', false)];
for iw = 1:numel(Wv)
    for ic = 1:numel(CF)
        hd{end + 1} = sprintf('ds%d_%d', Wv(iw), ic); %#ok<AGROW>
        hd{end + 1} = sprintf('dg%d_%d', Wv(iw), ic); %#ok<AGROW>
    end
end
hd{end + 1} = 'nees60';
hd{end + 1} = 'dref';
hd = [hd, xp.names3];
if wh
    hd = [hd, xp.names_wh];
end
fprintf(fid, '%s\n', strjoin(hd, ','));
n = 0;
for is = 1:numel(tab)
    for im = 1:numel(flyers)
        f = fullfile(od, sprintf('%s_%s_%d.mat', prefix, flyers{im}, tab(is).seed));
        if ~exist(f, 'file')
            continue;
        end
        Z = load(f);
        o = Z.r.mis.mr(strcmp({Z.r.mis.mr.leg}, 'nm'));
        if isempty(o) || ~o.entered || isempty(o.S)
            continue;
        end
        j = find(strcmp(Z.r.bank, flyers{im}), 1);
        e = o.S.env;
        te = o.t_entry - Z.r.t_loss;
        q = p3n_export_eval(e, j, te, Wv, dref, xp);
        if isnan(q.r95)
            continue;
        end
        c = e.e1cal;
        cal = NaN(1, 8);
        if ~isempty(c) && isfield(c, 'ok') && c.ok
            cc = c.c(:);
            if numel(cc) ~= 2
                cc = [NaN; NaN];            % the mixed form (2 x 2) is not used by these flyers
            end
            u = [1; 0];                     % the final pass's course: +x (north), the GNSS zone is x < s_e (NM)
            rm = c.rmse_hold(:).';
            cal = [cc.', c.sig_rel(:).', rm(1:2), u.'*c.w(:), [-u(2), u(1)]*c.w(:)];
        end
        ak = NaN(1, 5);
        if isfield(e, 'akf') && ~isempty(e.akf)
            ak = [e.akf.R_am(:).', e.akf.R_g(:).'];
            ak = [ak, NaN(1, 5 - numel(ak))];
            ak = ak(1:5);
        end
        ak3 = NaN(1, 2);                    % the 3D extras of an akf3 flyer: the baro R and the GNSS row 3 R (ap_export has 5 akf columns)
        if isfield(e, 'akf') && ~isempty(e.akf) && isfield(e.akf, 'R_b') && numel(e.akf.R_g) >= 3
            ak3 = [e.akf.R_b(1), e.akf.R_g(3)];
        end
        lw = NaN(1, 4);
        if isfield(e, 'e2law') && ~isempty(e.e2law)
            lw = [e.e2law.sig, e.e2law.T, e.e2law.q, e.e2law.sn];
        end
        lv = NaN(1, 3);
        if isfield(e, 'e2law_v') && ~isempty(e.e2law_v)
            lv = [e.e2law_v.sig, e.e2law_v.T, e.e2law_v.q];
        end
        cal_ok = NaN;                       % 1 / 0: the calibration fit's ok flag (bug L13: cal_c1 is NaN for a 2 x 2 fit and when ok = 0); NaN: no calibration
        if ~isempty(c) && isfield(c, 'ok')
            cal_ok = double(logical(c.ok));
        end
        row = [q.r95, q.kd, cal, e.dn0(:).', e.ram0(:).', e.gust0(:).', ak, lw, q.L, q.cen, q.st, q.nees60, strcmp(dref, 'entry'), ...
            q.alt_err, q.nees3_60, Z.r.frac_sat, Z.r.frac_clamp, lv, ak3, cal_ok];
        fprintf(fid, '%d,%s,%s,%s', tab(is).seed, flyers{im}, tab(is).class, tab(is).vib);
        if wh
            row = [row, q.wh];
        end
        fprintf(fid, ',%.6g', row);
        fprintf(fid, '\n');
        n = n + 1;
    end
end
fclose(fid);
fprintf('P3N export: %d rows (segment x flyer) to %s\n', n, fout);
end
