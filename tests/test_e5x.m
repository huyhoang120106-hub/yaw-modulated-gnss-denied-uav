% TEST_E5X E2 v5, the strapdown base (E5X_DYN, E5X_STEP; flyers e2cm5, e0cm5; analysis/staged/env/E2v5_design.md). Why: L31d found that e3x predicts the horizontal
%   velocity from the drag model of (v - wind), so after the GNSS loss the velocity follows the wind estimate; v5 predicts it from the accelerometer (INS / PX4 form)
%   and keeps the drag as a measurement. The old flyers must stay as they were (E0-std frozen, tag e0-std).
%   J  F of E5X_DYN (rows p, v, th) against central differences at random states with S_a, b_a, wind nonzero; the gyro rows, om, the wind and GNSS-error rows
%      equal E3X_DYN's; the velocity does not depend on the drag (a is the same for any v, wind, kd)
%   H  hover without wind: no drift in 3 s with every measurement on; a constant accelerometer reading is integrated (v = a t) and E3X_STEP_V2 does not do that
%   Q  Q(v, v) = (q_v^2 + acc_nd^2) dt I at any attitude; GNSS velocity row as in v2
%   M  injected faults (7): each mutated copy of E5X_DYN / E5X_STEP is caught by the detector of E5X_TEST_HELPER
%   T  no truth in the new files (static scan; a planted file is found by the same scan); every p3n_flyers value keeps its class tag
%   O  the old flyers are unchanged: P3N_FLYER_STEP equals the pre-change step bit for bit (commit 404f2df, E5X_TEST_HELPER refstep) for every older flyer;
%      they carry no strapdown field; e2cm5 / e0cm5 are e2cm3 / e0cm3 plus fc.strap, e0cm5 does not apply the law
%   F  a v5 flyer steps through GNSS fixes, then a GNSS outage, with finite P and the E2 post block running
% Seeds: dev block 92801-92850 (S5 unit and mechanics checks only): this file takes 92834 and 92835 (free before it: 92814, 92834, 92835). No flight, no test or
% calibration seed. Values marked TEST ONLY are not mission values. Every %% section runs alone (bugs L14, L22, L26): shared variables are in this preamble.
root = add_project_paths();
for d = {'wpr', 'wpn', 'p3d', 'p2'}
    addpath(fullfile(root, 'experiments', d{1}));
end
p = params_default();
c = sk8_px4_params(p);
pw = wpn_sk8px4(p, wpr_params(p), c, 'WORST');
p3 = p3_sk8px4(p3_params(pw), c);
n3 = p3n_params(pw, p3);
dt = 1/pw.imu.rate;
ge = round(pw.imu.rate/p3.gnss.rate);
ix = e3x_index();
sens0 = struct('acc', [0; 0; -p.g], 'head', 0, 'zb', 0, 'zg', [0; 0; 0]);     % TEST ONLY: hover sample
mk = @(nm) c0_test_helper('flyer', nm, pw, p3, c, n3, sens0);
old_names = {'e3x0', 'e2cm', 'e0cm', 'iaer', 'iaert', 'vb', 'vbt', 'iaer100', 'iaert100', 'e2cm2', 'e0cm2', 'iaer2', 'iaert2', 'iaer1002', 'iaert1002', 'vb2', 'vbt2', 'e2cm3', 'e0cm3'};
Fm = mk('e2cm5');
em5 = Fm.em;
zg0 = [0.3; -0.2; 0.1];                         % TEST ONLY: a GNSS position sample
zv0 = [0.5; -0.4; 0.05];                        % TEST ONLY: a GNSS velocity sample

%% J Jacobian against central differences, shared rows with E3X_DYN, no drag in the velocity
emax = e5x_test_helper('jac', em5, 20, 92834);
fprintf('test_e5x J: max relative Jacobian error %.2e\n', emax);
assert(emax <= 1e-4, 'F of e5x_dyn differs from the central differences');
rs = rand_stream(92835);
x = e5x_test_helper('state', ix, rs, em5);
gyro = 0.3*stream_randn(rs, 3, 1);
acc = [0.5; -0.3; -9.9] + 0.1*stream_randn(rs, 3, 1);
[F5, a5, om5, fb5] = e5x_dyn(x, gyro, acc, em5);
[F3, ~, om3] = e3x_dyn(x, gyro, acc, em5);
assert(isequal(om5, om3), 'the corrected body rate must be E3X_DYN''s');
for blk = {ix.th, ix.wg, ix.beta}
    assert(isequal(F5(blk{1}, :), F3(blk{1}, :)), 'the attitude, gust and GNSS-error rows must be E3X_DYN''s');
end
assert(isequal(F5(ix.p, :), F3(ix.p, :)));
dragcols = [ix.v, ix.wbar, ix.wz, ix.wg, ix.kd];
assert(all(all(F5(ix.v, dragcols) == 0)), 'the drag, kd and the wind must not drive the velocity in v5');
assert(any(any(F3(ix.v, dragcols) ~= 0)), 'the E3X_DYN rows must (control of this test)');
% a does not depend on v, the wind, kd
x2 = x;
x2(ix.nv) = x2(ix.nv) + [3; -2; 1];
x2(ix.wbar + 10) = x2(ix.wbar + 10) + 4;
x2(ix.kd + 10) = x2(ix.kd + 10)*2;
x2(ix.nwz) = x2(ix.nwz) + 1;
[~, a2] = e5x_dyn(x2, gyro, acc, em5);
assert(isequal(a2, a5), 'the strapdown acceleration must not depend on v, the wind or kd');
% a is R (f - b_a) + g with fb of the stated form
R = quat2rot_hamilton(x(ix.nq));
r = x(ix.nrest);
u = acc(1:2) - r(1:2);
Sa = [r(22) r(23); r(24) r(25)];
assert(norm(a5 - ([0; 0; p.g] + R*[u - Sa*u; acc(3) - r(3)])) < 1e-12 && norm(fb5 - [u - Sa*u; acc(3) - r(3)]) < 1e-12);

%% H hover without wind does not drift; a constant accelerometer reading is integrated
ok = e5x_test_helper('detect', em5, p.g);
fprintf('test_e5x H: detector [jac hover follow Qiso bias] = %s\n', mat2str(double(ok)));
assert(all(ok), 'the behaviour detector fails on the unmutated e5x');
% the v2 step does NOT follow the accelerometer (the drag model predicts the horizontal acceleration): the contrast that justifies v5
emf = em5;
emf.R_acc = [1e12; 1e12];
emf.kd_meas = 'schmidt';
[x3, P3] = e3x_init([0; 0; -p.g], 0, 0, [0; 0; 0], emf);
[x5, P5] = e3x_init([0; 0; -p.g], 0, 0, [0; 0; 0], emf);
for k = 1:400
    [x3, P3] = e3x_step_v2(x3, P3, [0; 0; 0], [0.5; 0; -p.g], 0, [], [], [], emf);
    [x5, P5] = e5x_step(x5, P5, [0; 0; 0], [0.5; 0; -p.g], 0, [], [], [], emf);
end
fprintf('test_e5x H: v_x after 2 s of a 0.5 m/s^2 reading: e3x_step_v2 %.4f, e5x_step %.4f (strapdown 1.0)\n', x3(ix.nv(1)), x5(ix.nv(1)));
assert(abs(x3(ix.nv(1))) < 0.1 && abs(x5(ix.nv(1)) - 1) < 5e-3);

%% Q process noise, the GNSS velocity row
rs = rand_stream(92835);
xq = e5x_test_helper('state', ix, rs, em5);
[~, Pq, iq] = e5x_step(xq, em5.P0, [0; 0; 0], [0.2; -0.1; -p.g], 0.1, [], [], [], em5);
assert(max(max(abs(iq.Q(ix.v, ix.v) - (em5.q_v^2 + em5.acc_nd^2)*dt*eye(3)))) < 1e-15, 'Q(v, v) must be isotropic');
% the wind rows of Q follow em.sig_h, tau_h, q_wbar (the law the flyer identified, E3G_POST)
emq = em5;
emq.sig_h = 2.5;
emq.tau_h = 7;
emq.q_wbar = 0.07;
[~, ~, iq2] = e5x_step(xq, em5.P0, [0; 0; 0], [0.2; -0.1; -p.g], 0.1, [], [], [], emq);
assert(abs(iq2.Q(ix.wbar(1), ix.wbar(1)) - 0.07^2*dt) < 1e-15);
assert(abs(iq2.Q(ix.wg(1), ix.wg(1)) - 2.5^2*(1 - exp(-2*dt/7))) < 1e-14, 'the gust Q must follow the applied law');
% the GNSS velocity row: 3 extra rows, H = [0 I] on v, the state moves toward zv (as test_e3x_v2 V1)
xs = Fm.x;
[xa, Pa, ia] = e5x_step(xs, Fm.P, [0.01; -0.02; 0.005], [0.2; -0.1; -p.g], 0.01, [], zg0, [], em5);
zv1 = xs(ix.nv) + [1; 0; 0];
[xb, Pb, ib] = e5x_step(xs, Fm.P, [0.01; -0.02; 0.005], [0.2; -0.1; -p.g], 0.01, [], zg0, zv1, em5);
assert(size(ib.H, 1) == size(ia.H, 1) + 3 && isequal(ib.H(end-2:end, ix.v), eye(3)) && isequal(ib.Rm(end-2:end, end-2:end), diag(em5.R_vel)));
assert(xb(ix.nv(1)) - xa(ix.nv(1)) > 0.1 && xb(ix.nv(1)) - xa(ix.nv(1)) < 1 && trace(Pb(ix.v, ix.v)) < trace(Pa(ix.v, ix.v)));
% a missing R_vel is an error, not a silent default
em0 = rmfield(em5, 'R_vel');
bad = false;
try
    e5x_step(xs, Fm.P, [0; 0; 0], [0; 0; -p.g], 0, [], [], zv1, em0);
catch
    bad = true;
end
assert(bad, 'a missing em.R_vel must raise an error');

%% M injected faults are caught
mut = {
    'e5x_dyn.m', '-skew(R*fb)', 'skew(R*fb)', 'sign of F(v, th)';
    'e5x_dyn.m', 'F(ix.v, ix.ba) = R*blkdiag(-(eye(2) - SaM), -1);', 'F(ix.v, ix.ba(3)) = -R(:, 3);', 'F(v, ba) only the z column (the e3x form)';
    'e5x_dyn.m', 'a = [0; 0; g] + R*fb;', 'a = R*fb;', 'gravity forgotten';
    'e5x_dyn.m', 'u = acc(1:2) - ba(1:2);', 'u = acc(1:2) + ba(1:2);', 'bias sign in the specific force';
    'e5x_dyn.m', 'fb = [u - SaM*u; acc(3) - ba(3)];', 'fb = [u + SaM*u; acc(3) - ba(3)];', 'S_a sign in fb (F(v, S_a) no longer its derivative)';
    'e5x_step.m', '[F, a, om] = e5x_dyn(x, gyro, acc, em);', '[F, a, om] = e3x_dyn(x, gyro, acc, em);', 'step predicts with the drag model (e3x_dyn)';
    'e5x_step.m', 'em.acc_nd^2*dt*(R*R.'')', 'em.acc_nd^2*dt*(R(:, 3)*R(:, 3).'')', 'accelerometer noise on the z axis only (the e3x form)'};
caught = false(1, size(mut, 1));
for i = 1:size(mut, 1)
    dm = e5x_test_helper('mutate', mut{i, 1}, mut{i, 2}, mut{i, 3}, sprintf('m%d', i));
    addpath(dm, '-begin');
    clear e5x_dyn e5x_step
    try
        okm = e5x_test_helper('detect', em5, p.g);
        caught(i) = ~all(okm);
    catch
        caught(i) = true;                       % a mutant that errors is caught too
    end
    rmpath(dm);
    rmdir(dm, 's');
    clear e5x_dyn e5x_step
end
fprintf('test_e5x M: caught %d of %d injected faults\n', sum(caught), numel(caught));
assert(all(caught), ['not caught: ' strjoin(mut(~caught, 4).', '; ')]);
okb = e5x_test_helper('detect', em5, p.g);
assert(all(okb), 'after the mutants the unmutated files must pass again');
% a mutation text that is absent is an error of the helper itself
bad = false;
try
    e5x_test_helper('mutate', 'e5x_dyn.m', 'text that is not in the file', 'x', 'none');
catch
    bad = true;
end
assert(bad);

%% T no truth in the new files; class tags of p3n_flyers
tdir = tempname();
mkdir(tdir);
pf = fullfile(tdir, 'planted.m');
fid = fopen(pf, 'w');
fprintf(fid, 'function y = planted(a)\ny = a.truth + a.truth_drag + p3n_params + x_true + Ss.s_gv + D.u_gv + D.Ngv; %% truth in a comment is ignored\nend\n');
fclose(fid);
names = {'truth', 'truth_drag', 'p3n_params', 'x_true', 's_gv', 'u_gv', 'Ngv', 'orc'};
sets = {{fullfile(root, 'estimator'), {'e5x_dyn.m', 'e5x_step.m'}}, {tdir, {'planted.m'}}};
nhit = zeros(1, 2);
for ps = 1:2
    for i = 1:numel(sets{ps}{2})
        lines = regexp(fileread(fullfile(sets{ps}{1}, sets{ps}{2}{i})), '\r?\n', 'split');
        for j = 1:numel(lines)
            code = lines{j};
            k = strfind(code, '%');
            if ~isempty(k)
                code = code(1:k(1) - 1);
            end
            for m = 1:numel(names)
                if ~isempty(regexp(code, ['(^|[^A-Za-z0-9_])' names{m} '([^A-Za-z0-9_]|$)'], 'once'))
                    nhit(ps) = nhit(ps) + 1;
                end
            end
        end
    end
end
assert(nhit(1) == 0, 'a new estimator file names the truth');
assert(nhit(2) == 7, 'the scan must find every planted truth name');
[bad, nval] = p3_param_classes(fullfile(root, 'config', 'p3n_flyers.m'));
assert(isempty(bad) && nval > 20, ['p3n_flyers.m values without a class tag: ' strjoin(bad, '; ')]);
% a global would break rule 3; the new files declare none
for f = {'e5x_dyn.m', 'e5x_step.m'}
    assert(isempty(regexp(fileread(fullfile(root, 'estimator', f{1})), '(^|\n)\s*global\s', 'once')), 'a global variable in a new file');
end

%% O the old flyers are unchanged, the v5 flyers are their v3 base plus fc.strap
for i = 1:numel(old_names)
    nm = old_names{i};
    Fo = mk(nm);
    Fn = Fo;
    assert(~isfield(Fo.em, 'strapdown'), [nm ': an old flyer carries the strapdown switch']);
    for k = 1:60
        sg = v2_test_helper('sens', k, dt, p.g, ge, zg0 + 0.01*k, zv0 + 0.01*k);
        Fo = e5x_test_helper('refstep', Fo, sg);
        Fn = p3n_flyer_step(Fn, sg);
    end
    assert(isequaln(Fo, Fn), [nm ': P3N_FLYER_STEP differs from the pre-change step']);
end
fprintf('test_e5x O: %d old flyers equal the pre-change step bit for bit over 60 steps\n', numel(old_names));
for nm = {'e2cm5', 'e0cm5'}
    f5 = p3n_flyers(nm{1}, pw, p3);
    f3 = p3n_flyers([nm{1}(1:end-1) '3'], pw, p3);
    assert(isfield(f5, 'strap') && f5.strap && ~isfield(f3, 'strap'));
    f5c = rmfield(f5, 'strap');
    f5c.name = f3.name;
    assert(isequaln(f5c, f3), [nm{1} ': not its v3 configuration plus fc.strap']);
    F5 = mk(nm{1});
    F3 = mk([nm{1}(1:end-1) '3']);
    assert(F5.em.strapdown && F5.em.vel_fuse && strcmp(F5.kind, 'e3x') && isequal(F5.em.R_vel, F3.em.R_vel));
    assert(isequaln(F5.post, F3.post), [nm{1} ': built differently from its v3 base']);
    assert(isequaln(F5.x, F3.x) && isequaln(F5.P, F3.P), 'the initial state must equal the v3 base''s');
end
assert(p3n_flyers('e2cm5', pw, p3).post.e2_apply && ~p3n_flyers('e0cm5', pw, p3).post.e2_apply, 'e2cm5 applies the law, e0cm5 does not');
% the strapdown field on a competitor without the GNSS velocity is refused (with it, iaer5 ... vbt5 run AKF5_STEP since 2026-12-22: tests/test_akf5.m)
Fa = mk('iaer');
Fa.em.strapdown = true;
bad = false;
try
    p3n_flyer_step(Fa, v2_test_helper('sens', 1, dt, p.g, ge, zg0, zv0));
catch
    bad = true;
end
assert(bad, 'em.strapdown on an akf3 flyer without vel_fuse must raise an error');

%% F a v5 flyer: fixes, then an outage
for nm = {'e2cm5', 'e0cm5'}
    Fv = mk(nm{1});
    for k = 1:(3*ge)
        sg = v2_test_helper('sens', k, dt, p.g, ge, zg0, zv0);
        Fv = p3n_flyer_step(Fv, sg);
    end
    assert(all(isfinite(Fv.x)) && all(isfinite(Fv.P(:))) && isfinite(Fv.kl) == false);
    for k = (3*ge + 1):(8*ge)
        sg = v2_test_helper('sens', k, dt, p.g, ge, [], []);      % no fix: the outage
        sg.zg = [];
        sg.zv = [];
        Fv = p3n_flyer_step(Fv, sg);
    end
    assert(all(isfinite(Fv.x)) && all(isfinite(Fv.P(:))) && isfinite(Fv.kl), [nm{1} ': the flyer did not see its own outage']);
    assert(min(eig((Fv.P + Fv.P.')/2)) > -1e-9, 'P lost positive semidefiniteness');
    nav = p3n_flyer_nav(Fv);
    assert(all(isfinite(nav.v)) && isequal(size(nav.R), [3 3]) && all(isfinite(nav.om)));
    lg = p3n_flyer_log(Fv);
    assert(all(isfinite(lg.v)) && numel(lg.wind) == 3);
end
fprintf('test_e5x F: v5 flyers step through fixes and an outage, nav and log work\n');
disp('test_e5x: pass');
