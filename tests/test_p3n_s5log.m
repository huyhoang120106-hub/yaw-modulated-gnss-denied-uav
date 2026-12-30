% TEST_P3N_S5LOG Stage S5, ticket T-K1 (S5_criteria.md Section 5 item 3, bug L13): the log fields that the 5f checks read.
%   1  P3N_FLYER_EMV: the filter-state values em_entry / em0 carry (sig_h, tau_h, q_wbar, sig_v, tau_v, q_wz, P(39, 39)),
%      read from a planted model and covariance
%   2  e2cm in a scripted mission with a loss late enough for E2 to update: env.em_entry equals the law with the floors
%      (e3g_post.m:135-137), differs from env.em0 (the build values), counts law updates, keeps the vertical slots (reading A),
%      env.dm_entry is the drag model the flyer holds; P3N_RESULT carries r.out, r.cfg_sim, r.commit
%   3  e0cm: the law is identified (counted) but not applied: env.em_entry equals env.em0
%   4  a competitor (iaer: no law), e0p (kind e3p: its coefficients) and e0p_def (no calibration) write the fields too
%   5  export column cal_ok (bug L13): 1 / 0 for a calibrating flyer, NaN without a calibration
% Seeds: dev block 92801-92850, this file takes 92811 and 92812 (free in the ledger of decisions.md, 2026-12-13). Values marked TEST ONLY
% shorten the mission and are not mission values. Every %% section runs alone under runtests (bug L14). No flight on GitHub.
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
dt = 1/pw.imu.rate;
g1 = e1g_params(pw, wpr_params(pw));
wind = struct('mean', [-2; 1; 0], 'sigma_u', 0.5);
% the scripted short mission of test_e3g_flyer, with the loss late enough for E2's first update (t0 + T_min + T_upd, TEST ONLY)
cfg = struct('mode', 'flyer', 'c', c, 'T_draw', 230, 'wind', wind, 'wind_nom', struct('mean', [-2; 1; 0], 'sigma', 0.5), ...
    't_loss', 110.013, 'cal_sweep', 0, 'pre_fig8', false, 'traj', struct('t_start', 2, 't_stop', 6), ...
    'mis', struct('Tfwd', 5, 'loops', [1 1], 'horizon', 10, 'back', 10, 'cal_tail', 2, 'f8_amp', 2));
cfgs = cfg;                                  % the short loss of test_e3g_flyer for the flyers without E2
cfgs.T_draw = 300;                           % TEST ONLY: room for the ret_max fallback (120 s), hit on MATLAB R2022b (CI run 49150575447)
cfgs.t_loss = 14.013;
C0 = struct('p', pw, 'p3', p3, 'mp', mp, 'n3', n3, 'seg', [], 'cfg', cfg);
C0s = struct('p', pw, 'p3', p3, 'mp', mp, 'n3', n3, 'seg', [], 'cfg', cfgs);
seed = 92811;
flds = {'sig_h', 'tau_h', 'q_wbar', 'sig_v', 'tau_v', 'q_wz', 'P39'};

%% 1 P3N_FLYER_EMV on a planted model
em = e3x_model(pw, c, p3, [0.3; -0.5; 0.8], [0.2; -0.1], [6; 3; 0], 1.5, n3.e3x);
ix = em.ix;
em.sig_h = 1.25;
em.tau_h = 7.5;
em.q_wbar = 0.375;
em.sig_v = 0.625;
em.tau_v = 3.5;
em.q_wz = 0.0625;
P = zeros(ix.n);
P(ix.wz, ix.wz) = 2.5;
P(1, 1) = 99;                                % another entry must not be read
v = p3n_flyer_emv(em, P);
assert(isequal(fieldnames(v).', flds));
assert(v.sig_h == 1.25 && v.tau_h == 7.5 && v.q_wbar == 0.375 && v.sig_v == 0.625 && v.tau_v == 3.5 && v.q_wz == 0.0625 && v.P39 == 2.5);
v2 = p3n_flyer_emv(em, []);
assert(isnan(v2.P39) && v2.sig_h == 1.25, 'no covariance given: P39 NaN');
vn = p3n_flyer_emv([], []);
assert(isequal(fieldnames(vn).', flds) && all(structfun(@isnan, vn)), 'no model (e3p): every value NaN');

%% 2 e2cm: the law reaches the filter, the vertical slots stay, the drag model is logged
R = p3n_mission(C0, seed, 'e2cm');
assert(R.regained && R.entered);
r = p3n_result(R, 'e2cm');
env = r.env;
assert(isfield(env, 'em_entry') && isfield(env, 'em0') && isfield(env, 'n_law') && isfield(env, 'dm_entry'));
assert(isequal(fieldnames(env.em_entry).', flds) && isequal(fieldnames(env.em0).', flds));
law = env.e2law;
assert(~isempty(law) && isfinite(law.sig) && law.sig > 0 && law.T > 0 && law.q >= 0);
% the build values: a flyer made by P3N_SETUP with the same inputs, before any step
[S0, ~] = p3n_setup(pw, p3, mp, n3, seed, 'e2cm', [], cfg);
lg0 = p3n_flyer_log(S0.F);
assert(isequal(env.em0, lg0.emv), 'em0 is the flyer''s build values');
assert(env.em0.q_wz == 0 && env.em0.P39 == 0);
e = env.em_entry;
rel = @(a, b) abs(a - b)/max(abs(b), eps);
assert(rel(e.sig_h, max(law.sig, g1.sig_floor)) <= 1e-12 && rel(e.tau_h, law.T) <= 1e-12 && rel(e.q_wbar, max(law.q, g1.e2_qfloor)) <= 1e-12);
d3 = [rel(e.sig_h, env.em0.sig_h), rel(e.tau_h, env.em0.tau_h), rel(e.q_wbar, env.em0.q_wbar)];
assert(max(d3) > 1e-6, 'the law reached the filter');
assert(numel(env.n_law) == 2 && env.n_law(2) >= 1 && env.n_law(1) >= env.n_law(2), 'law updates identified / applied');
assert(rel(e.sig_v, env.em0.sig_v) <= 1e-12 && rel(e.tau_v, env.em0.tau_v) <= 1e-12, 'reading A: the vertical slots stay');
assert(e.q_wz == 0 && e.P39 == 0);
% the drag model held at the entry is the flyer's final one
Fe = R.S.F;
assert(isequal(env.dm_entry.d0, Fe.em.dm.d0) && isequal(env.dm_entry.D1, Fe.em.dm.D1) && isequal(env.dm_entry.D2, Fe.em.dm.D2) && env.dm_entry.m == Fe.em.m);
% the result file's per-flight fields
assert(isfield(r, 'out') && islogical(r.out) && ~r.out);
assert(isfield(r, 'cfg_sim') && isstruct(r.cfg_sim) && isempty(fieldnames(r.cfg_sim)));
assert(isfield(r, 'commit') && ischar(r.commit));
fprintf('test_p3n_s5log 2: e2cm: sig_h %.4g (build %.4g), tau_h %.4g (%.4g), q %.4g (%.4g); updates identified %d applied %d\n', ...
    e.sig_h, env.em0.sig_h, e.tau_h, env.em0.tau_h, e.q_wbar, env.em0.q_wbar, env.n_law);

%% 3 e0cm: identified, counted, not applied
R = p3n_mission(C0, seed, 'e0cm');
assert(R.entered);
r = p3n_result(R, 'e0cm');
env = r.env;
assert(~isempty(env.e2law) && isfinite(env.e2law.sig));
assert(env.n_law(1) >= 1 && env.n_law(2) == 0, 'e0cm identifies the law and never applies it');
assert(isequal(env.em_entry, env.em0), 'e2_apply false leaves the filter nominal');

%% 4 the other kinds write the fields
for nm = {'iaer', 'e0p', 'e0p_def'}
    R = p3n_mission(C0s, 92812, nm{1});
    r = p3n_result(R, nm{1});
    env = r.env;
    assert(isfield(env, 'em_entry') && isfield(env, 'em0') && isfield(env, 'n_law') && isfield(env, 'dm_entry'));
    if ~R.entered && ~strcmp(nm{1}, 'iaer')
        % e0p may not get back to the fixes on this short scripted mission (bug L16, MATLAB CI run 49151144435): the entry
        % fields then stay empty, as for a non-entered 2D flight; the PX4-class non-entry rate is checked at 5f/5g (C1)
        assert(isempty(env.em_entry) && isempty(env.dm_entry) && isempty(r.mis.mr), '%s: entry fields without an entry', nm{1});
        fprintf('test_p3n_s5log 4: %s did not enter on this short mission (allowed here, see L16)\n', nm{1});
        continue
    end
    assert(R.entered, '%s did not enter', nm{1});
    switch nm{1}
        case 'iaer'
            assert(env.n_law(1) == 0 && env.n_law(2) == 0 && isequal(env.em_entry, env.em0) && isequal(fieldnames(env.em_entry).', flds));
            assert(isfield(env.dm_entry, 'D2') && env.dm_entry.m == R.S.F.em.m);
        otherwise
            assert(all(structfun(@isnan, env.em_entry)) && all(structfun(@isnan, env.em0)));
            assert(env.n_law(1) == 0 && env.n_law(2) == 0);
            assert(isfield(env.dm_entry, 'bcoef') && isfield(env.dm_entry, 'mcoef') && isfield(env.dm_entry, 'rho'));
            assert(isequal(env.dm_entry.bcoef, R.S.F.s.bcoef) && env.dm_entry.mcoef == R.S.F.s.mcoef);
    end
    if strcmp(nm{1}, 'e0p_def')
        assert(isempty(env.e1cal));
    end
end

%% 5 export column cal_ok (bug L13)
tdir = tempname();
mkdir(tdir);
tab = p3n_seg_table(fullfile(root, 'data', 's3_segments.csv'));
e = struct();
e.t = 0:300;
nt = numel(e.t);
e.d = 5*e.t;
e.pt = [5*e.t; zeros(1, nt)];
e.ev = NaN(4, nt);
e.ev(3, :) = 0.125*max(e.t - 100, 0);
e.ev(4, :) = 0;
e.Pp = NaN(6, nt);
e.Pp(4, :) = 4;
e.Pp(5, :) = 0;
e.Pp(6, :) = 4;
e.e = [NaN(1, nt); abs(e.ev(3, :))];
e.kd = NaN(4, nt);
e.kd(3, :) = 1;
e.kd(4, :) = 1;
e.ez = 0.5*ones(1, nt);
e.Pz = [4*ones(1, nt); zeros(2, nt)];
e.dn0 = [0.3; 0.4];
e.ram0 = [0.5; 0.6];
e.gust0 = [0.7; 0.8];
e.e2law = [];
e.e2law_v = [];
e.akf = [];
cal_in = {[], struct('ok', true, 'form', 'Q', 'c', [0.04; 0.03], 'sig_rel', [0.05; 0.06], 'rmse_hold', [0.1 0.2], 'w', [0.1; 0.2], 'n', 150), ...
    struct('ok', false, 'form', '', 'c', [NaN; NaN], 'sig_rel', [NaN; NaN], 'rmse_hold', [NaN NaN], 'w', [NaN; NaN], 'n', 50), ...
    struct('ok', true, 'form', 'M', 'c', [0.1 0.04; 0.2 0.03], 'sig_rel', [0.05; 0.06], 'rmse_hold', [0.1 0.2], 'w', [0.1; 0.2], 'n', 150)};
want = [NaN 1 0 1];
for i = 1:numel(cal_in)
    e.e1cal = cal_in{i};
    r = struct('seed', tab(1).seed, 'flyer', 'e2cm', 'bank', {{'e2cm'}}, 't_loss', 0, 'frac_sat', 0, 'frac_clamp', 0);
    r.mis.mr = struct('man', 0, 't_det', 1, 'regained', true, 't_regain', 2, 'emax_ret', NaN, 'entered', true, 't_entry', 100, ...
        'T_relearn', 180, 'S', struct('env', e), 'leg', 'nm', 'err', struct('ba', NaN), 'fallback', false);
    od = fullfile(tdir, sprintf('r%d', i));
    mkdir(od);
    save(fullfile(od, sprintf('pl_e2cm_%d.mat', tab(1).seed)), 'r', '-v7');
    fx = fullfile(od, 'f.csv');
    assert(p3n_export(od, fx, [20 50], 'pl', 'entry', {'e2cm'}) == 1);
    fid = fopen(fx);
    hx = strsplit(strtrim(fgetl(fid)), ',');
    vx = strsplit(strtrim(fgetl(fid)), ',');
    fclose(fid);
    assert(strcmp(hx{end}, 'cal_ok'), 'cal_ok is the last column');
    cok = str2double(vx{end});
    assert(isequaln(cok, want(i)), 'case %d: cal_ok %g, want %g', i, cok, want(i));
    if i == 3
        assert(isnan(str2double(vx{strcmp(hx, 'cal_c1')})), 'cal_c1 stays NaN when the fit failed (the column cal_ok tells it)');
    end
end
disp('test_p3n_s5log: pass');
