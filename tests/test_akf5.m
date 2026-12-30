% TEST_AKF5 IAE-R and VB-AKF on the strapdown base of E2 v5 (AKF5_STEP; flyers iaer5, iaert5, iaer1005, iaert1005, vb5, vbt5; user 2026-12-22;
%   analysis/staged/env/AKF5_design.md). Why: e2cm5 was compared with competitors still on the older v2 base, so part of its lead came from the base.
%   K  before adaptation AKF5_STEP equals E5X_STEP (every combination of baro / GNSS position / GNSS velocity); the velocity follows the accelerometer;
%      Q is E5X_STEP's; with full windows the step equals E5X_STEP carrying the windows' R; AKF3_STEP_V2 does not (control)
%   M  injected faults (6) are caught by the detector of AKF5_TEST_HELPER
%   C  each *5 competitor is its v2 configuration plus fc.strap: the same path, calibration, adaptive settings, initial state; no E2 law, no noise awareness
%   S  the strapdown field is refused for an akf3 flyer without the GNSS velocity and for the oracle kind
%   T  no truth in AKF5_STEP
%   F  each flyer steps through fixes and an outage with finite P
%   G  short scripted missions (TEST ONLY values): S5_CHECK reads iaer5 / vb5, the base took effect against iaer2, the calibration fit ran
% The older flyers stay bit-identical: tests/test_e5x.m O. Seeds: dev block 92801-92850 (mechanics only): 92835 (unit inputs, as TEST_E5X), 92833 (the short flights of
% TEST_P3N_V5CHECK). No flight on GitHub, no seed 93xxx / 94xxx. Every %% section runs alone (L14, L22, L26): shared variables are in this preamble.
root = add_project_paths();
for d = {'wpr', 'wpn', 'p3d', 'p2'}
    addpath(fullfile(root, 'experiments', d{1}));
end
addpath(fullfile(root, 'checks'));
p = params_default();
c = sk8_px4_params(p);
pw = wpn_sk8px4(p, wpr_params(p), c, 'WORST');
p3 = p3_sk8px4(p3_params(pw), c);
n3 = p3n_params(pw, p3);
dt = 1/pw.imu.rate;
ge = round(pw.imu.rate/p3.gnss.rate);
sens0 = struct('acc', [0; 0; -p.g], 'head', 0, 'zb', 0, 'zg', [0; 0; 0]);     % TEST ONLY: hover sample
mk = @(nm) c0_test_helper('flyer', nm, pw, p3, c, n3, sens0);
names5 = {'iaer5', 'iaert5', 'iaer1005', 'iaert1005', 'vb5', 'vbt5'};
F0 = mk('iaer5');
em = F0.em;
ix = em.ix;
zg0 = [0.3; -0.2; 0.1];                         % TEST ONLY: a GNSS position sample
zv0 = [0.5; -0.4; 0.05];                        % TEST ONLY: a GNSS velocity sample

%% K equal to E5X_STEP before adaptation, strapdown, adapted R applied
ok = akf5_test_helper('detect', em, 92835);
fprintf('test_akf5 K: detector [equal follow Q adapted info] = %s\n', mat2str(double(ok)));
assert(all(ok), 'the detector fails on the unmutated akf5_step');
% control: the v2 step (drag-model prediction) differs, so the equality above is not trivial
A = akf5_test_helper('A', 'iaer', em, Inf);
[x5, ~] = akf5_step(F0.x, F0.P, [0; 0; 0], [0.5; 0; -p.g], 0, [], [], [], em, A);
[x3, ~] = akf3_step_v2(F0.x, F0.P, [0; 0; 0], [0.5; 0; -p.g], 0, [], [], [], em, A);
assert(max(abs(x5 - x3)) > 1e-6, 'akf5_step must not equal akf3_step_v2');

%% M injected faults are caught
mut = {
    '[F, a, om] = e5x_dyn(x, gyro, acc, em);', '[F, a, om] = e3x_dyn(x, gyro, acc, em);', 'the old drag-model prediction';
    'em.acc_nd^2*dt*(R*R.'')', 'em.acc_nd^2*dt*(R(:, 3)*R(:, 3).'')', 'accelerometer noise on the z axis only';
    'nv - Hv*dx', 'nv', 'velocity group ignores the earlier correction';
    'ng - Hg*dx', 'ng', 'position group ignores the earlier correction';
    'Hv, diag(em.R_vel(:)), keep)', 'Hv, 9*diag(em.R_vel(:)), keep)', 'wrong velocity noise';
    'em.R_baro, keep, A.b, A.n_iter)', 'em.R_baro, keep, akf3_init(struct(''mode'', ''iaer'', ''N_am'', 5, ''N_b'', 5, ''N_g'', 5, ''rho_am'', 1, ''rho_b'', 1, ''rho_g'', 1, ''n_iter'', 2, ''alpha0'', 1), R0, em.R_baro, em.R_gnss, n).b, A.n_iter)', 'baro window forgotten at every step'};
caught = false(1, size(mut, 1));
for i = 1:size(mut, 1)
    dm = e5x_test_helper('mutate', 'akf5_step.m', mut{i, 1}, mut{i, 2}, sprintf('a%d', i));
    addpath(dm, '-begin');
    clear akf5_step
    try
        okm = akf5_test_helper('detect', em, 92835);
        caught(i) = ~all(okm);
    catch
        caught(i) = true;                       % a mutant that errors is caught too
    end
    rmpath(dm);
    rmdir(dm, 's');
    clear akf5_step
end
fprintf('test_akf5 M: caught %d of %d injected faults\n', sum(caught), numel(caught));
assert(all(caught), ['not caught: ' strjoin(mut(~caught, 3).', '; ')]);
okb = akf5_test_helper('detect', em, 92835);
assert(all(okb), 'after the mutants the unmutated file must pass again');

%% C the *5 competitors are their v2 configuration plus fc.strap
fe = p3n_flyers('e2cm5', pw, p3);
for i = 1:numel(names5)
    nm = names5{i};
    n2 = [nm(1:end - 1) '2'];
    f5 = p3n_flyers(nm, pw, p3);
    f2 = p3n_flyers(n2, pw, p3);
    assert(isfield(f5, 'strap') && f5.strap && f5.vel && ~isfield(f2, 'strap') && strcmp(f5.name, nm));
    f5c = rmfield(f5, 'strap');
    f5c.name = f2.name;
    assert(isequaln(f5c, f2), [nm ': not its v2 configuration plus fc.strap']);
    assert(strcmp(f5.path, 'nm') && ~f5.post.e2 && ~f5.post.noise_adapt && ~isfield(f5.post, 'e2_v3'), [nm ': a competitor must not get E2''s parts']);
    F5 = mk(nm);
    F2 = mk(n2);
    assert(F5.em.strapdown && F5.em.vel_fuse && strcmp(F5.kind, 'akf3') && ~isfield(F2.em, 'strapdown'));
    assert(isequaln(rmfield(F5.em, 'strapdown'), F2.em) && isequaln(F5.x, F2.x) && isequaln(F5.P, F2.P) && isequaln(F5.post, F2.post));
    assert(isequaln(F5.A, F2.A) && isequaln(F5.akf_set, F2.akf_set), [nm ': the adaptive block must be the v2 flyer''s (published settings)']);
end
assert(isequal(fe.strap, true) && isequal(fe.vel, true), 'the base switches are those of e2cm5');
assert(isequal(mk('e2cm5').em.R_vel, em.R_vel), 'the GNSS velocity noise is that of e2cm5');
assert(isequal(mk('iaer1005').akf_set.N_used(1), 100) && isequal(mk('iaer5').akf_set.N_used(1), 20), 'windows 100 and 20 epochs');
[bad, nval] = p3_param_classes(fullfile(root, 'config', 'p3n_flyers.m'));
assert(isempty(bad) && nval > 20, ['p3n_flyers.m values without a class tag: ' strjoin(bad, '; ')]);

%% S the strapdown field is refused where it is not built
ref = {'iaer', 'e2oi3'};
for i = 1:numel(ref)
    Fa = mk(ref{i});
    Fa.em.strapdown = true;
    id = '';
    try
        p3n_flyer_step(Fa, v2_test_helper('sens', 1, dt, p.g, ge, zg0, zv0));
    catch err
        id = err.identifier;
    end
    assert(strcmp(id, 'p3n_flyer_step:strap'), [ref{i} ': em.strapdown must be refused']);
end

%% T no truth in the new file
code = regexprep(fileread(fullfile(root, 'estimator', 'akf5_step.m')), '%[^\n]*', '');
pat = '(^|[^A-Za-z0-9_])(truth|truth_drag|p3n_params|x_true|s_gv|u_gv|Ngv|orc|global)([^A-Za-z0-9_]|$)';
assert(isempty(regexp(code, pat, 'once')), 'akf5_step.m names the truth or a global');
assert(~isempty(regexp('a = b.truth + 1;', pat, 'once')), 'the scan must find a planted name');

%% F every flyer: fixes, then an outage
for i = 1:numel(names5)
    Fv = mk(names5{i});
    for k = 1:(3*ge)
        Fv = p3n_flyer_step(Fv, v2_test_helper('sens', k, dt, p.g, ge, zg0, zv0));
    end
    assert(all(isfinite(Fv.x)) && all(isfinite(Fv.P(:))) && isinf(Fv.kl));
    for k = (3*ge + 1):(8*ge)
        Fv = p3n_flyer_step(Fv, v2_test_helper('sens', k, dt, p.g, ge, [], []));
    end
    assert(all(isfinite(Fv.x)) && all(isfinite(Fv.P(:))) && isfinite(Fv.kl), [names5{i} ': the flyer did not see its own outage']);
    assert(min(eig((Fv.P + Fv.P.')/2)) > -1e-9, 'P lost positive semidefiniteness');
    lg = p3n_flyer_log(Fv);
    assert(all(isfinite(lg.v)) && ~isempty(lg.akf) && all(isfinite(lg.akf.R_am)) && all(lg.akf.R_am > 0));
end
fprintf('test_akf5 F: %d flyers step through fixes and an outage\n', numel(names5));

%% G short scripted missions read by S5_CHECK
mp = p3_mission_params(pw, p3);
wind = struct('mean', [-2; 1; 0], 'sigma_u', 0.5);
cfg = struct('mode', 'flyer', 'c', c, 'T_draw', 230, 'wind', wind, 'wind_nom', struct('mean', [-2; 1; 0], 'sigma', 0.5), ...
    't_loss', 110.013, 'cal_sweep', 0, 'pre_fig8', false, 'traj', struct('t_start', 2, 't_stop', 6), ...      % TEST ONLY: short mission
    'mis', struct('Tfwd', 5, 'loops', [1 1], 'horizon', 10, 'back', 10, 'cal_tail', 2, 'f8_amp', 2));
seed = 92833;
fs = {'iaer5', 'vb5', 'iaer2'};
od = tempname();
mkdir(od);
E = cell(1, 3);
for i = 1:3
    C0 = struct('p', pw, 'p3', p3, 'mp', mp, 'n3', n3, 'seg', [], 'cfg', cfg);
    R = p3n_mission(C0, seed, fs{i});
    r = p3n_result(R, fs{i});
    E{i} = r.env;
    save(fullfile(od, sprintf('v5_%s_%d.mat', fs{i}, seed)), 'r', '-v7');
end
T = s5_check('v5', od, '', '', struct('seeds', seed, 'flyers', {fs}));
hd = T(1, :);
col = @(nm) cell2mat(T(2:end, strcmp(hd, nm))).';
fprintf('test_akf5 G: entered %s, cal_ok %s, tilt_max %s, akf_N_am %s\n', mat2str(col('entered')), mat2str(col('cal_ok')), mat2str(col('tilt_max'), 3), mat2str(col('akf_N_am')));
assert(all(col('readable') == 1) && all(col('log_finite') == 1) && isequal(col('entered'), [1 1 1]));
assert(isequal(col('strap_flag'), [1 1 0]) && isequal(col('vel_fused'), [1 1 1]) && isequal(col('v3_flag'), [0 0 0]));
assert(all(col('cal_present') == 1) && all(col('law_present') == 0), 'the calibration fit ran (cal_ok 0 on this short hop, as in test_akf3 F), no E2 law');
assert(all(col('tilt_max') < pi/2), 'no flip');
n = min(size(E{1}.ev, 2), size(E{3}.ev, 2));
assert(max(max(abs(E{1}.ev(3:4, 1:n) - E{3}.ev(3:4, 1:n)))) > 1e-6, 'the strapdown base did not take effect in the flight');
rmdir(od, 's');
disp('test_akf5: pass');
