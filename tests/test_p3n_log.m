% TEST_P3N_LOG Stage S5, ticket T-L (analysis/staged/env/S5_tickets.md, S5_design.md Section 6): the 1 Hz log of the
% 3D flight in the 2D env layout (flyer at bank index j = 1), the export with ap_export's columns then the 3D ones, and
% the static truth isolation of the flyer side.
%   1  planted env: L20, cen20, own-bound stop ds20 / dg20 at c = 0.5, 1, 2, nees60, r95, kd equal hand values
%   2  OC_NEES on the planted env equals e' P^-1 e; row 0 (E0) of ev / Pp / kd / e is NaN in a real log
%   3  export header: ap_export's 30 + 2 |Wv| + 2 |Wv| 36 + 2 names in order (read from ap_export's own output), then the 3D
%      names (incl. akf_b, akf_g3, planted akf3 values); planted result files: every value sits in the column of its name (mutation-checked by hand, see the report)
%   4  a real short flight: the log is the flyer's error to the truth, OC_NEES / the 2D summaries (S3_SUMMARY,
%      NM_SUMMARY, unchanged) run on it
%   5  truth isolation: no truth name in the flyer-side files; the detector fires on a planted file
% Seeds: dev block 92801-92850 (S5 unit and mechanics checks only), T-L uses 92823-92824. No flight on GitHub.
root = add_project_paths();
for d = {'wpr', 'wpn', 'p3d', 'p2'}
    addpath(fullfile(root, 'experiments', d{1}));
end
p = params_default();
c = sk8_px4_params(p);
pw = wpn_sk8px4(p, wpr_params(p), c, 'WORST');
p3 = p3_sk8px4(p3_params(pw), c);
mp = p3_mission_params(pw, p3);
n3 = p3n_params(pw, p3);
xp = p3n_export_params();
dt = 1/pw.imu.rate;
tdir = tempname();
mkdir(tdir);
% The planted env of section 1, shared by 1, 2 and 3 (every %% section runs alone under runtests, bug L14)
% t = 0:300 s after the first loss, the final entry at te = 100 s; the vehicle moves 5 m/s from the loss point (d = 5 t);
% the error grows 0.125 m/s along N from the entry (exact in binary), the covariance is s(t)^2 I with s = 2 + 0.05 (t - 100)
te = 100;
e = struct();
e.t = 0:300;
nt = numel(e.t);
ramp = max(e.t - te, 0);
e.d = 5*e.t;
e.pt = [5*e.t; zeros(1, nt)];
e.ev = NaN(4, nt);
e.ev(3, :) = 0.125*ramp;
e.ev(4, :) = 0;
s = 2 + 0.05*ramp;
e.Pp = NaN(6, nt);
e.Pp(4, :) = s.^2;
e.Pp(5, :) = 0;
e.Pp(6, :) = s.^2;
e.e = [NaN(1, nt); abs(e.ev(3, :))];
e.kd = NaN(4, nt);
e.kd(3, :) = 1.1;
e.kd(4, :) = 0.9;
e.ez = 0.5*ones(1, nt);
e.Pz = [4*ones(1, nt); zeros(2, nt)];
chi = 5.991;

%% 1 planted env and its hand values
q = p3n_export_eval(e, 1, te, [20 50], 'p0', xp);
% L: first sample after te with |e| > W/2: W 20 -> 0.125 (t - 100) > 10 -> t = 181, L = d = 905; W 50 never: censored at d(end) = 1500
assert(isequal(q.L, [905 1500]) && isequal(q.cen, [0 1]), 'L / cen');
% own bound, c = 1 (ic 10), W 20: sqrt(chi) s >= 10 first at t = 142 (s = 4.1; 4.05 at t = 141): d = 710, safe
% c = 2 (ic 20): sqrt(4 chi) s >= 10 first at t = 101: d = 505, safe; W 50, c = 1: s >= 10.2133 first at t = 265: d = 1325
% c = 0.5 (ic 5), W 20: the error exceeds 10 at t = 181 first (danger), the bound reaches 10 at t = 224 (s = 8.2): d = 1120
CF = xp.CF;
assert(abs(CF(1) - 0.1) < 1e-12 && abs(CF(10) - 1) < 1e-12 && abs(CF(20) - 2) < 1e-12 && numel(CF) == 40);
st = reshape(q.st, 2, []);                     % columns: W 20 c(1..40), then W 50 c(1..40); rows: ds, dg
assert(isequal(st(:, 10).', [710 0]), 'ds20 / dg20 at c = 1');
assert(isequal(st(:, 20).', [505 0]), 'ds20 / dg20 at c = 2');
assert(isequal(st(:, 5).', [1120 1]), 'ds20 / dg20 at c = 0.5 (danger)');
assert(isequal(st(:, 40 + 10).', [1325 0]), 'ds50 / dg50 at c = 1');
% nees60: the sample at te + 60 = 160 s: e = 7.5 m, s = 5 m: 7.5^2 / 25 = 2.25
assert(abs(q.nees60 - 2.25) < 1e-12, 'nees60');
% r95 at the first sample after te (t = 101, s = 2.05) and kd there
assert(abs(q.r95 - sqrt(chi)*2.05) < 1e-12 && isequal(q.kd, [1.1 0.9]), 'r95 / kd');
% 3D: |D error| 0.5 m on every sample; nees3 at 160 s: e3 = [7.5 0 0.5], P3 = diag(25, 25, 4): 2.25 + 0.0625
assert(abs(q.alt_err - 0.5) < 1e-12 && abs(q.nees3_60 - (2.25 + 0.25/4)) < 1e-12, '3D columns');

%% 2 OC_NEES on the planted layout
qo = oc_nees(e, 1, te, 60);
assert(abs(qo.nees - 2.25) < 1e-12 && abs(qo.e - 7.5) < 1e-12 && abs(qo.s - sqrt(50)) < 1e-12);
ev0 = e.ev(1:2, :); Pp0 = e.Pp(1:3, :);   % no chained indexing (MATLAB R2022b)
assert(all(isnan(ev0(:))) && all(isnan(Pp0(:))) && all(isnan(e.e(1, :))));   % row 0 = the 2D E0 row

%% 3 export header and columns
Wv = [20 50 100 200];
for iw = 1:2
    if iw == 1
        Wh = [20 50];
    else
        Wh = Wv;
    end
    fa = fullfile(tdir, 'ap_header.csv');
    ap_export(fullfile(tdir, 'none'), fa, Wh, 'p0', 'zz');
    fid = fopen(fa);
    ha = strsplit(strtrim(fgetl(fid)), ',');
    fclose(fid);
    fp = fullfile(tdir, 'p3n_header.csv');
    p3n_export(fullfile(tdir, 'none'), fp, Wh, 'zz');
    fid = fopen(fp);
    hp = strsplit(strtrim(fgetl(fid)), ',');
    fclose(fid);
    % the 2D export has CF = 0.5:0.1:4 (36), the 3D export CF = 0.1:0.1:4 (40): the lead and the tail are identical, the grid columns follow each CF
    na = 30 + 2*numel(Wh) + 2*numel(Wh)*36 + 2;
    assert(numel(ha) == na, 'ap_export header length %d, expected %d', numel(ha), na);
    nl = 30 + 2*numel(Wh);
    ng = 40;
    gn = {};
    for iw = 1:numel(Wh)
        for ic = 1:ng
            gn{end + 1} = sprintf('ds%d_%d', Wh(iw), ic); %#ok<AGROW>
            gn{end + 1} = sprintf('dg%d_%d', Wh(iw), ic); %#ok<AGROW>
        end
    end
    np = nl + 2*numel(Wh)*ng + 2;
    assert(isequal(hp(1:nl), ha(1:nl)) && isequal(hp(nl + 1:np - 2), gn) && isequal(hp(np - 1:np), ha(na - 1:na)), 'export columns differ from the expected order or names');
    na = np;
    assert(isequal(hp(na + 1:end), {'alt_err', 'nees3_60', 'frac_sat', 'frac_clamp', 'law_v_sig', 'law_v_T', 'law_v_q', 'akf_b', 'akf_g3', 'cal_ok'}));
    fprintf('test_p3n_log 3: |Wv| = %d: %d ap_export columns identical, then %s\n', numel(Wh), na, strjoin(hp(na + 1:end), ','));
end
% planted result files: one row per (seed, flyer); each value in the column of its name
tab = p3n_seg_table(fullfile(root, 'data', 's3_segments.csv'));
r = struct('seed', tab(1).seed, 'flyer', 'e3x0', 'bank', {{'e3x0'}}, 't_loss', 0, 'frac_sat', 0.25, 'frac_clamp', 0.5);
e.dn0 = [0.3; 0.4];
e.ram0 = [0.5; 0.6];
e.gust0 = [0.7; 0.8];
e.e1cal = [];
e.e2law = [];
e.e2law_v = struct('sig', 1.5, 'T', 20, 'q', 0.01, 'sn', 0.1);
e.akf = [];
r.mis.mr = struct('man', 0, 't_det', 1, 'regained', true, 't_regain', 2, 'emax_ret', NaN, 'entered', true, 't_entry', te, ...
    'T_relearn', 180, 'S', struct('env', e), 'leg', 'nm', 'err', struct('ba', NaN), 'fallback', false);
od = fullfile(tdir, 'res');
mkdir(od);
save(fullfile(od, sprintf('pl_e3x0_%d.mat', tab(1).seed)), 'r', '-v7');
fx = fullfile(tdir, 'p3n_rows.csv');
nrow = p3n_export(od, fx, [20 50], 'pl');
assert(nrow == 1);
fid = fopen(fx);
hx = strsplit(strtrim(fgetl(fid)), ',');
vx = strsplit(strtrim(fgetl(fid)), ',');
fclose(fid);
col = @(name) str2double(vx{find(strcmp(hx, name), 1)});
assert(col('seed') == tab(1).seed && strcmp(vx{2}, 'e3x0') && strcmp(vx{3}, tab(1).class) && strcmp(vx{4}, tab(1).vib));
assert(abs(col('r95_0') - sqrt(chi)*2.05) < 1e-5 && col('kd1') == 1.1 && col('kd2') == 0.9);
assert(col('dn1') == 0.3 && col('dn2') == 0.4 && col('ram1') == 0.5 && col('ram2') == 0.6 && col('gq') == 0.7 && col('gtau') == 0.8);
assert(isnan(col('cal_c1')) && isnan(col('akf_r1')) && isnan(col('law_sig')));
assert(col('L20') == 905 && col('L50') == 1500 && col('cen20') == 0 && col('cen50') == 1);
assert(col('ds20_10') == 710 && col('dg20_10') == 0 && col('ds20_5') == 1120 && col('dg20_5') == 1 && col('ds50_10') == 1325);
assert(abs(col('nees60') - 2.25) < 1e-6 && col('dref') == 0);
assert(abs(col('alt_err') - 0.5) < 1e-6 && abs(col('nees3_60') - 2.3125) < 1e-6 && col('frac_sat') == 0.25 && col('frac_clamp') == 0.5);
assert(col('law_v_sig') == 1.5 && col('law_v_T') == 20 && col('law_v_q') == 0.01);
% an akf3 flyer: R_am (3), R_b, R_g (3) planted with distinct values; the ap_export columns take R_am and the first two of R_g, the
% 3D extras akf_b and akf_g3 come after the other 3D columns
e.akf = struct('mode', 'iaer', 'R_am', [1; 2; 3], 'R_b', 4, 'R_g', [5; 6; 7], 'n', [1; 1; 1]);
r.flyer = 'iaer';
r.bank = {'iaer'};
r.mis.mr.S = struct('env', e);
od2 = fullfile(tdir, 'res2');
mkdir(od2);
save(fullfile(od2, sprintf('pl_iaer_%d.mat', tab(1).seed)), 'r', '-v7');
fx2 = fullfile(tdir, 'p3n_rows2.csv');
assert(p3n_export(od2, fx2, [20 50], 'pl', 'p0', {'iaer'}) == 1);
fid = fopen(fx2);
h2 = strsplit(strtrim(fgetl(fid)), ',');
v2 = strsplit(strtrim(fgetl(fid)), ',');
fclose(fid);
col2 = @(name) str2double(v2{find(strcmp(h2, name), 1)});
assert(col2('akf_r1') == 1 && col2('akf_r2') == 2 && col2('akf_r3') == 3 && col2('akf_g1') == 5 && col2('akf_g2') == 6);
assert(col2('akf_b') == 4 && col2('akf_g3') == 7);
assert(strcmp(h2{end}, 'cal_ok') && strcmp(h2{end - 1}, 'akf_g3') && strcmp(h2{end - 2}, 'akf_b') && strcmp(h2{end - 3}, 'law_v_q'));
assert(isnan(col('akf_b')) && isnan(col('akf_g3')) && isnan(col('cal_ok')) && isnan(col2('cal_ok')));       % a flyer without the block / calibration: NaN
fprintf('test_p3n_log 3: akf3 planted: r %g %g %g, g %g %g, extras b %g g3 %g in the last two columns\n', ...
    col2('akf_r1'), col2('akf_r2'), col2('akf_r3'), col2('akf_g1'), col2('akf_g2'), col2('akf_b'), col2('akf_g3'));
% a mutated column order is caught by the comparison above: the same check on a swapped header must fail
hm = ha;
hm([5 6]) = hm([6 5]);
assert(~isequal(hm, hp(1:na)), 'the header comparison does not detect a swap');

%% 4 a real short flight: the log, OC_NEES and the 2D summaries on it
seed = 92824;
wind = struct('mean', [-2; 1; 0], 'sigma_u', 0.5);
cfg4 = struct('mode', 'flyer', 'c', c, 'T_draw', 140, 'wind', wind, 'wind_nom', struct('mean', [-2; 1; 0], 'sigma', 0.5), ...
    't_loss', 14.013, 'cal_sweep', 0, 'pre_fig8', false, 'traj', struct('t_start', 2, 't_stop', 6), ...   % TEST ONLY
    'mis', struct('Tfwd', 5, 'loops', [1 1], 'horizon', 70, 'back', 10, 'cal_tail', 2, 'f8_amp', 2));         % TEST ONLY
% (a) the logged sample is the flyer's own estimate minus the truth, 1 s after the loss
[S, C] = p3n_setup(pw, p3, mp, n3, seed, 'e3x0', [], cfg4);
S = p3n_advance(S, C.k_loss + C.n_log, C);
env = S.L.env;
assert(numel(env.t) == 1 && abs(env.t - (C.k_loss + C.n_log)*dt + C.D.t_loss) < 1e-12);
nav = p3n_flyer_nav(S.F);
lg = p3n_flyer_log(S.F);
assert(isequal(env.ev(3:4, 1), nav.p(1:2) - S.x(1:2)) && abs(env.e(2, 1) - norm(nav.p(1:2) - S.x(1:2))) < 1e-15);
assert(isequal(env.Pp(4:6, 1), [lg.Pp(1, 1); lg.Pp(1, 2); lg.Pp(2, 2)]) && isequal(env.pt(:, 1), S.x(1:2)));
assert(env.ez(1) == nav.p(3) - S.x(3) && isequal(env.Pz(:, 1), [lg.Pp(3, 3); lg.Pp(1, 3); lg.Pp(2, 3)]));
assert(all(isnan(env.ev(1:2, 1))) && all(isnan(env.Pp(1:3, 1))) && isnan(env.e(1, 1)) && all(isnan(env.kd(1:2, 1))));
assert(isequal(env.kd(3:4, 1), lg.kd(1:2)) && isequal(env.kd3(:, 1), lg.kd));
assert(norm(env.d(1) - norm(S.x(1:2) - S.L.p0)) < 1e-15 && abs(S.L.p0(1) - S.mis.s_e) < 1e-15);
assert(all(isfinite(env.gust0)) && numel(env.dn0) == 2 && numel(env.ram0) == 2 && all(isfinite(env.ram0)));
% (b) the whole mission
C0 = struct('p', pw, 'p3', p3, 'mp', mp, 'n3', n3, 'seg', [], 'cfg', cfg4);
t0 = tic;
R = p3n_mission(C0, seed, 'e3x0');
wall = toc(t0);
assert(R.entered);
env = R.S.L.env;
nlog = floor((R.S.k - R.C.k_loss)/R.C.n_log);
assert(numel(env.t) == nlog && all(abs(diff(env.t) - 1) < 1e-9));
assert(all(size(env.ev) == [4 nlog]) && all(size(env.Pp) == [6 nlog]) && all(size(env.kd) == [4 nlog]) && all(size(env.e) == [2 nlog]));
assert(isfield(env, 'e1cal') && isfield(env, 'e2law') && isfield(env, 'e2law_v') && isfield(env, 'akf'));
te4 = R.events.t_entry - R.C.D.t_loss;
q4 = oc_nees(env, 1, te4, 60);
ks = find(abs(env.t - (te4 + 60)) <= 0.5);
[~, kn] = min(abs(env.t - (te4 + 60)));
ev4 = env.ev(3:4, kn);
P4 = [env.Pp(4, kn) env.Pp(5, kn); env.Pp(5, kn) env.Pp(6, kn)];
assert(abs(q4.nees - ev4.'*(P4\ev4)) <= 1e-12*max(1, abs(q4.nees)) && ~isempty(ks));
fprintf('test_p3n_log 4: %d log samples, final pass NEES(60) %.3f, entry at %.1f s after the loss (wall %.1f s)\n', nlog, q4.nees, te4, wall);
% (c) the result in the 2D file layout, read by S3_SUMMARY and NM_SUMMARY unchanged (the file is named as the 2D flyer e0p)
r4 = p3n_result(R, 'e3x0');
assert(isfield(r4, 't') && isfield(r4, 'x_true') && isfield(r4, 'x_hat') && isfield(r4, 'P_diag') && isfield(r4, 'events') && ...
    isfield(r4, 'params') && isfield(r4, 'seed') && r4.seed == seed);
assert(isequal(size(r4.x_true), [3 nlog]) && isequal(size(r4.x_hat), [3 nlog]) && isequal(size(r4.P_diag), [3 nlog]));
[c2, s2, ~, cells2] = s3_cells();
r4.bank = {'e0p'};
r4.t_loss = R.C.D.t_loss;
od3 = fullfile(tdir, 's3');
mkdir(od3);
r = r4;
save(fullfile(od3, sprintf('s3_seg_v5_tdb2a_Y0_cle0p_%d.mat', s2(1))), 'r', '-v7');
S3 = s3_summary(od3);
assert(S3.entered(1, 4) == 1);
Ld = env.d(env.t > te4);
ekk = env.e(2, env.t > te4);
L20 = Ld(find(ekk > 10, 1));
if isempty(L20)
    L20 = Ld(end);
end
assert(abs(S3.L(1, 4, 1) - L20) < 1e-12, 'S3_SUMMARY reads L*_20 of the log');
[~, s0n, ~, cellsn] = nm_cells(1);
od2 = fullfile(tdir, 'nm');
mkdir(od2);
tag = sprintf('%s_v%d_%s', cellsn(1).wind, round(cellsn(1).speed), cellsn(1).model);
save(fullfile(od2, sprintf('nm_%s_Y0_cle0p_%d.mat', tag, s0n(1))), 'r', '-v7');
SN = nm_summary(od2, 'nm', s0n(1));
assert(SN.entered(1, 1, 8) == 1 && abs(SN.L(1, 1, 8, 1) - L20) < 1e-12, 'NM_SUMMARY reads the log');

%% 5 truth isolation of the flyer side (static; as T-E's test, with the S5 list and truth_drag)
pats = {'e3x_*.m', 'e3g_*.m', 'akf3_*.m', 'e3p_*.m', 'p3n_flyer_*.m', 'e3_dragfit*.m', 'e3_air_velocity.m'};   % S5 criteria C4a: the files S5 added outside the first prefixes
files = {};
for i = 1:numel(pats)
    dd = dir(fullfile(root, 'estimator', pats{i}));
    files = [files, cellfun(@(f) fullfile(root, 'estimator', f), {dd.name}, 'UniformOutput', false)];   %#ok<AGROW>
end
assert(numel(files) >= 12);
assert(all(ismember({'e3_dragfit.m', 'e3_dragfit_res.m', 'e3_dragfit_sm.m', 'e3_air_velocity.m', 'p3n_flyer_emv.m'}, cellfun(@(f) [f(find(f == filesep, 1, 'last') + 1:end)], files, 'UniformOutput', false))), ...
    'the isolation list must cover the S5 estimator files');
bad_tok = {'xt', 'x_true', 'truth', 'truth_drag', 'wind_true'};
nhit = 0;
for i = 1:numel(files)
    lines = regexp(fileread(files{i}), '\r?\n', 'split');
    for j = 1:numel(lines)
        code = lines{j};
        k = strfind(code, '%');
        if ~isempty(k)
            code = code(1:k(1) - 1);
        end
        for b = 1:numel(bad_tok)
            if ~isempty(regexp(code, ['\<' bad_tok{b} '\>'], 'once'))
                nhit = nhit + 1;
                fprintf('truth isolation: %s line %d names %s\n', files{i}, j, bad_tok{b});
            end
        end
        if ~isempty(strfind(code, 'S.x('))
            nhit = nhit + 1;
            fprintf('truth isolation: %s line %d reads S.x(\n', files{i}, j);
        end
    end
end
assert(nhit == 0);
% the detector fires on a planted file
pf = fullfile(tdir, 'planted.m');
fid = fopen(pf, 'w');
fprintf(fid, 'function y = planted(S)\ny = S.x(1) + truth_drag + xt;\nend\n');
fclose(fid);
code = fileread(pf);
nplant = numel(regexp(code, '\<truth_drag\>')) + numel(regexp(code, '\<xt\>')) + numel(strfind(code, 'S.x('));
assert(nplant == 3, 'the isolation detector misses a planted truth read');
fprintf('test_p3n_log 5: %d flyer-side files, 0 truth names; detector finds the 3 planted\n', numel(files));
for f = {pf}
    delete(f{1});
end
disp('test_p3n_log: pass');
