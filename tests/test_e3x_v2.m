% TEST_E3X_V2 E2 v2 base: the e3x / akf3 flyers with the GNSS VELOCITY fused (E3X_STEP_V2, AKF3_STEP_V2; flyers e2cm2 e0cm2 iaer2 iaert2
%   iaer1002 iaert1002 vb2 vbt2). Why: the PX4 diagnosis on 120 dev logs found the e3x base fuses the GNSS position only (velocity at the loss
%   0.57 m/s against PX4's 0.12 m/s); the old flyers must stay as they were (E0-std frozen, tag e0-std).
%   V0  with zv = [] the v2 steps equal E3X_STEP and AKF3_STEP bit for bit (the velocity group is the only difference)
%   V1  the velocity update: 3 extra rows, H = [0 I] on the error velocity ix.v, innovation zv - v, R = em.R_vel, the state moves toward zv,
%       the velocity covariance falls, the correction is the Kalman one of the rows the step reports
%   V2  R_vel comes from the reported speed accuracy sacc (n3.e3p, the PX4 port's source) and is the same for flights whose TRUE velocity
%       noise differs; the new files name no truth (static scan, a planted file is found by the same scan)
%   V3  the old flyers are unchanged: P3N_FLYER_STEP equals the pre-change step bit for bit (flyers e3x0 e2cm e0cm iaer iaert vb vbt iaer100
%       iaert100, synthetic samples with a GNSS velocity), they carry no vel_fuse; each v2 flyer is its base configuration plus fc.vel (the L27
%       re-made samples of E3G_POST stay: the post settings are the base's); the p3n_flyers tags
%   V4  short flights (3 unit-test seeds): the velocity error of e2cm2 at the loss is smaller than that of e2cm on every seed
% Seeds: dev block 92801-92850 (S5 unit and mechanics checks only): 92841-92843 in V4, 92841-92842 in V2. No flight on GitHub, no test or
% calibration seed. Values marked TEST ONLY are not mission values. Every %% section runs alone (bugs L14, L22, L26): shared variables are in
% this preamble.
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
ge = round(pw.imu.rate/p3.gnss.rate);
ix = e3x_index();
sens0 = struct('acc', [0; 0; -p.g], 'head', 0, 'zb', 0, 'zg', [0; 0; 0]);     % TEST ONLY: hover sample
mk = @(nm) c0_test_helper('flyer', nm, pw, p3, c, n3, sens0);
old_names = {'e3x0', 'e2cm', 'e0cm', 'iaer', 'iaert', 'vb', 'vbt', 'iaer100', 'iaert100'};
new_names = {'e2cm2', 'e0cm2', 'iaer2', 'iaert2', 'iaer1002', 'iaert1002', 'vb2', 'vbt2'};
zg0 = [0.3; -0.2; 0.1];                         % TEST ONLY: a GNSS position sample
zv0 = [0.5; -0.4; 0.05];                        % TEST ONLY: a GNSS velocity sample
cfgf = struct('mode', 'flyer', 'c', c, 'T_draw', 30, 'wind', struct('mean', [-2; 1; 0], 'sigma_u', 0.5), ...
    'wind_nom', struct('mean', [-2; 1; 0], 'sigma', 0.5), 't_loss', 14.013, 'cal_sweep', 0, 'pre_fig8', false, ...
    'traj', struct('t_start', 2, 't_stop', 6), ...
    'mis', struct('Tfwd', 5, 'loops', [1 1], 'horizon', 10, 'back', 10, 'cal_tail', 2, 'f8_amp', 2));   % TEST ONLY: as test_e3g_flyer
vexp = n3.e3p.sacc;                             % the expected velocity std (the PX4 port's reported speed accuracy)
Rexp = max([vexp^2; vexp^2; (n3.e3p.vz_factor*vexp)^2], n3.e3p.r_floor^2);

%% V0 zv = [] gives the frozen steps, bit for bit
Fe = mk('e2cm2');
for kk = 1:2
    sg = [];
    if kk == 2
        sg = zg0;
    end
    zb = 0.05*kk;
    [x1, P1, i1] = e3x_step(Fe.x, Fe.P, [0.01; -0.02; 0.005], [0.2; -0.1; -p.g], 0.01, zb, sg, Fe.em);
    [x2, P2, i2] = e3x_step_v2(Fe.x, Fe.P, [0.01; -0.02; 0.005], [0.2; -0.1; -p.g], 0.01, zb, sg, [], Fe.em);
    assert(isequal(x1, x2) && isequal(P1, P2) && isequal(i1.nu, i2.nu) && isequal(i1.Rm, i2.Rm) && isequal(i1.H, i2.H), 'e3x_step_v2 with zv = [] differs from e3x_step');
    Fa = mk('iaer2');
    [x1, P1, A1, i1] = akf3_step(Fa.x, Fa.P, [0.01; -0.02; 0.005], [0.2; -0.1; -p.g], 0.01, zb, sg, Fa.em, Fa.A);
    [x2, P2, A2, i2] = akf3_step_v2(Fa.x, Fa.P, [0.01; -0.02; 0.005], [0.2; -0.1; -p.g], 0.01, zb, sg, [], Fa.em, Fa.A);
    assert(isequal(x1, x2) && isequal(P1, P2) && isequal(A1, A2) && isequal(i1.nu, i2.nu), 'akf3_step_v2 with zv = [] differs from akf3_step');
end
fprintf('test_e3x_v2 V0: zv = [] equals e3x_step and akf3_step bit for bit\n');

%% V1 the velocity update
Fe = mk('e2cm2');
xs = Fe.x;
gy = [0.01; -0.02; 0.005];
ac = [0.2; -0.1; -p.g];
zv1 = xs(ix.nv) + [1; 0; 0];                    % TEST ONLY: a sample 1 m/s north of the prediction's velocity (before the step: the prediction moves it by < 0.01)
[xa, Pa, ia] = e3x_step_v2(xs, Fe.P, gy, ac, 0.01, [], zg0, [], Fe.em);
[xb, Pb, ib] = e3x_step_v2(xs, Fe.P, gy, ac, 0.01, [], zg0, zv1, Fe.em);
assert(size(ib.H, 1) == size(ia.H, 1) + 3 && numel(ib.nu) == numel(ia.nu) + 3);
n = ix.n;
Hv = zeros(3, n);
Hv(:, ix.v) = eye(3);
assert(isequal(ib.H(end-2:end, :), Hv), 'the velocity rows must be [0 I 0] on the error velocity');
assert(isequal(ib.nu(end-2:end), zv1 - ib.x_pred(ix.nv)), 'the innovation must be zv - v at the prediction');
assert(isequal(ib.Rm(end-2:end, end-2:end), diag(Fe.em.R_vel)), 'the velocity noise must be em.R_vel');
dv = xb(ix.nv) - xa(ix.nv);
assert(dv(1) > 0.1 && dv(1) < 1, 'the velocity must move toward zv, not past it');
assert(trace(Pb(ix.v, ix.v)) < trace(Pa(ix.v, ix.v)), 'the velocity covariance must fall');
% the correction is the Kalman one of the reported rows (the consider rows get no gain)
K = ib.P_pred*ib.H.'/(ib.H*ib.P_pred*ib.H.' + ib.Rm);
K(ix.consider, :) = 0;
dxk = K*ib.nu;
assert(max(abs(xb(ix.nv) - (ib.x_pred(ix.nv) + dxk(ix.v)))) < 1e-12, 'the injected velocity is not the Kalman correction of the reported rows');
% the akf3 base: same rows
Fa = mk('iaer2');
zv1a = Fa.x(ix.nv) + [1; 0; 0];
[~, Paa, ~, iaa] = akf3_step_v2(Fa.x, Fa.P, gy, ac, 0.01, [], zg0, [], Fa.em, Fa.A);
[xab, Pab, ~, iab] = akf3_step_v2(Fa.x, Fa.P, gy, ac, 0.01, [], zg0, zv1a, Fa.em, Fa.A);
[xaa, ~, ~, ~] = akf3_step_v2(Fa.x, Fa.P, gy, ac, 0.01, [], zg0, [], Fa.em, Fa.A);
assert(numel(iab.nu) == numel(iaa.nu) + 3 && isequal(iab.nu(end-2:end), zv1a - iab.x_pred(ix.nv)));
assert(xab(ix.nv(1)) - xaa(ix.nv(1)) > 0.1 && xab(ix.nv(1)) - xaa(ix.nv(1)) < 1 && trace(Pab(ix.v, ix.v)) < trace(Paa(ix.v, ix.v)));
% no velocity noise given: an error, not a silent default
em0 = Fe.em;
em0 = rmfield(em0, 'R_vel');
ok = false;
try
    e3x_step_v2(xs, Fe.P, gy, ac, 0.01, [], zg0, zv1, em0);
catch
    ok = true;
end
assert(ok, 'a missing em.R_vel must raise an error');
fprintf('test_e3x_v2 V1: dv north %.3f of 1 m/s, trace Pvv %.3e -> %.3e\n', dv(1), trace(Pa(ix.v, ix.v)), trace(Pb(ix.v, ix.v)));

%% V2 R_vel from the reported accuracy, not the truth; no truth in the new files
sd = [92841, 92842];
sgv = zeros(1, 2);
Rv = zeros(3, 2);
for i = 1:2
    cfg2 = cfgf;
    cfg2.T_draw = 5;
    [S2, ~] = p3n_setup(pw, p3, mp, n3, sd(i), 'e2cm2', [], cfg2);
    sgv(i) = S2.Ss.s_gv;                        % the TRUE per-flight velocity std (read here to show it differs; the filter never sees it)
    Rv(:, i) = S2.F.em.R_vel;
end
assert(abs(sgv(1) - sgv(2)) > 1e-4, 'the two seeds must have different true velocity noise');
assert(isequal(Rv(:, 1), Rv(:, 2)) && max(abs(Rv(:, 1) - Rexp)) < 1e-15, 'R_vel must be the sacc value, the same on every seed');
fprintf('test_e3x_v2 V2: true sigma_v %.4f %.4f, R_vel sigma %.4f (sacc %.4f)\n', sgv, sqrt(Rv(1, 1)), vexp);
tdir = tempname();
mkdir(tdir);
pf = fullfile(tdir, 'planted.m');
fid = fopen(pf, 'w');
fprintf(fid, 'function y = planted(a)\ny = a.truth + a.truth_drag + p3n_params + x_true + Ss.s_gv + D.u_gv + D.Ngv; %% truth in a comment is ignored\nend\n');
fclose(fid);
names = {'truth', 'truth_drag', 'p3n_params', 'x_true', 's_gv', 'u_gv', 'Ngv'};
sets = {{fullfile(root, 'estimator'), {'e3x_step_v2.m', 'akf3_step_v2.m', 'p3n_flyer_make.m'}}, {tdir, {'planted.m'}}};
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
assert(nhit(2) == numel(names), 'the scan must find every planted truth name');

%% V3 the old flyers are unchanged, the v2 flyers are their base plus the velocity
for i = 1:numel(old_names)
    nm = old_names{i};
    Fo = mk(nm);
    Fn = Fo;
    assert(~isfield(Fo.em, 'vel_fuse') && ~isfield(Fo.em, 'R_vel'), [nm ': an old flyer carries the velocity switch']);
    for k = 1:60
        sg = v2_test_helper('sens', k, dt, p.g, ge, zg0 + 0.01*k, zv0 + 0.01*k);
        Fo = v2_test_helper('oldstep', Fo, sg);
        Fn = p3n_flyer_step(Fn, sg);
    end
    assert(isequaln(Fo, Fn), [nm ': P3N_FLYER_STEP differs from the pre-change step']);
end
fprintf('test_e3x_v2 V3: %d old flyers equal the pre-change step bit for bit over 60 steps with GNSS velocity samples\n', numel(old_names));
for i = 1:numel(new_names)
    nm = new_names{i};
    f2 = p3n_flyers(nm, pw, p3);
    f1 = p3n_flyers(nm(1:end-1), pw, p3);
    assert(isfield(f2, 'vel') && f2.vel && ~isfield(f1, 'vel'));
    f2c = rmfield(f2, 'vel');
    f2c.name = f1.name;
    assert(isequaln(f2c, f1), [nm ': not its base configuration plus fc.vel']);
    F2 = mk(nm);
    assert(F2.em.vel_fuse && isequal(F2.em.R_vel, Rexp));
    F1 = mk(nm(1:end-1));
    assert(strcmp(F2.kind, F1.kind) && isequaln(F2.akf_set, F1.akf_set) && isequaln(F2.post, F1.post), [nm ': built differently from its base']);
end
f2 = p3n_flyers('e2cm2', pw, p3);
assert(f2.post.e2 && f2.post.e2_obs && f2.post.e2_apply && f2.post.cal && ~f2.post.cal_pre, 'e2cm2 must keep the E2 post block (L27 re-made samples in E3G_POST)');
[bad, nval] = p3_param_classes(fullfile(root, 'config', 'p3n_flyers.m'));
assert(isempty(bad) && nval > 20, ['p3n_flyers.m values without a class tag: ' strjoin(bad, '; ')]);
% a v2 flyer steps (both kinds) and fuses the velocity: its velocity covariance is below the base flyer's after the same fixes
for nm = {'e2cm', 'iaer'}
    Fb = mk(nm{1});
    Fv = mk([nm{1} '2']);
    for k = 1:ge
        sg = v2_test_helper('sens', k, dt, p.g, ge, zg0, zv0);
        Fb = p3n_flyer_step(Fb, sg);
        Fv = p3n_flyer_step(Fv, sg);
    end
    assert(trace(Fv.P(ix.v, ix.v)) < trace(Fb.P(ix.v, ix.v)), [nm{1} '2: the velocity covariance did not fall below its base']);
end

%% V4 velocity error at the loss, short flights (3 unit-test seeds)
sd = [92841, 92842, 92843];
ev = zeros(2, numel(sd));
for i = 1:numel(sd)
    for j = 1:2
        nm = {'e2cm', 'e2cm2'};
        [S4, C4] = p3n_setup(pw, p3, mp, n3, sd(i), nm{j}, [], cfgf);
        S4 = p3n_advance(S4, C4.k_loss, C4);
        assert(S4.k == C4.k_loss);
        ev(j, i) = norm(S4.F.x(ix.nv) - S4.x(4:6));       % the truth enters here only, to score the filter
    end
end
fprintf('test_e3x_v2 V4: velocity error at the loss [m/s], seeds %s\n  e2cm  %s\n  e2cm2 %s\n', mat2str(sd), mat2str(ev(1, :), 3), mat2str(ev(2, :), 3));
assert(all(ev(2, :) < ev(1, :)), 'the velocity error at the loss must be smaller with the velocity fused, on every seed');
disp('test_e3x_v2: pass');
