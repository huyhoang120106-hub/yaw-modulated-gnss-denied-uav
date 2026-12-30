% TEST_P3N_CONDITION The sensitivity conditions (S78_criteria.md Sections 17 and 20 item 8): P3N_CONDITION, its use in P3N_SETUP, the tags 'cimu', 'cmas' and 'cdrag' of S5_CHECK.
%   1  the values: 'imu' = the datasheet maxima, mass unchanged; 'mass' = 1.2 x mass, IMU unchanged; an unknown name is refused; every value carries a class tag
%   2  without cfg.cond nothing changes; with it only the truth side does: the flyer and the controller's platform are identical, the true mass / the true sensor errors are not
%   3  the sensors use the condition: same draws, noise larger by the density ratio; gyro scale error larger by 3 / 2
%   4  the tags name 139 x 5 flights ('cdrag': 139 x 7) and write the v5 header
%   5  'drag': the true drag is CB's linear fit, everything else of the set-up is identical, the flyer and the controller are not told
% Seed 92841 (dev block 92801-92850, mechanics only). No flight. Every section runs alone (L14, L22, L26).
root = add_project_paths();
for d = {'wpr', 'wpn', 'p3d', 'p2'}
    addpath(fullfile(root, 'experiments', d{1}));
end
addpath(fullfile(root, 'checks'));
p = params_default();
c = sk8_px4_params(p);
pw = wpn_sk8px4(p, wpr_params(p), c, 'WORST');
p3 = p3_sk8px4(p3_params(pw), c);
mp = p3_mission_params(pw, p3);
n3 = p3n_params(pw, p3);
seed = 92841;
base = struct('mode', 'flyer', 'c', c, 'T_draw', 140, 'wind', struct('mean', [-2; 1; 0], 'sigma_u', 0.5));     % TEST ONLY: a short Dryden set-up, not flown
ci = base;
ci.cond = 'imu';
cm = base;
cm.cond = 'mass';
a0 = p3n_condition('imu', pw);
b0 = p3n_condition('mass', pw);
[S0, C0] = p3n_setup(pw, p3, mp, n3, seed, 'e2cm5', [], base);
[Si, Ci] = p3n_setup(pw, p3, mp, n3, seed, 'e2cm5', [], ci);
[Sm, Cm] = p3n_setup(pw, p3, mp, n3, seed, 'e2cm5', [], cm);

%% 1 values
a = p3n_condition('imu', pw);
b = p3n_condition('mass', pw);
assert(a.mass == 1 && isequal(b.imu, pw.imu) && b.mass == 1.2);
assert(a.imu.gyro.noise_density == pw.imu.gyro.noise_density_max && a.imu.acc.noise_density == pw.imu.acc.noise_density_max && a.imu.gyro.scale_bound == pw.imu.gyro.scale_bound_max);
assert(a.imu.gyro.noise_density > pw.imu.gyro.noise_density && a.imu.acc.noise_density > pw.imu.acc.noise_density && a.imu.gyro.scale_bound > pw.imu.gyro.scale_bound);
id = 'none';
try
    p3n_condition('rain', pw);
catch err
    id = err.identifier;
end
assert(strcmp(id, 'p3n_condition:name'), id);
bad = p3_param_classes(fullfile(root, 'config', 'p3n_condition.m'));
assert(isempty(bad), 'untagged: %s', strjoin(bad, '; '));

%% 2 truth side only
assert(isequaln(C0.pl_ctrl, Ci.pl_ctrl) && isequaln(C0.pl_ctrl, Cm.pl_ctrl) && isequaln(C0.p, Ci.p) && isequaln(C0.p, Cm.p), 'the controller or the flight parameters changed');
assert(isequaln(S0.F.em, Si.F.em) && isequaln(S0.F.em, Sm.F.em) && isequal(S0.F.P, Sm.F.P) && isequal(S0.F.P, Si.F.P), 'the flyer was told');
assert(abs(Cm.pl.m - 1.2*C0.pl.m) < 1e-12 && isequaln(rmfield(Cm.pl, 'm'), rmfield(C0.pl, 'm')) && isequaln(Cm.sc.p, C0.sc.p) && isequaln(Cm.D, C0.D));
assert(isequaln(Ci.pl, C0.pl) && ~isequaln(Ci.sc.p.imu, C0.sc.p.imu) && isequaln(C0.sc.p, pw));

%% 3 the sensors
sg0 = diag(C0.D.ie.Sg);
sgi = diag(Ci.D.ie.Sg);
assert(max(abs(sgi - sg0*pw.imu.gyro.scale_bound_max/pw.imu.gyro.scale_bound)) < 1e-15 && isequal(C0.D.Ngyro, Ci.D.Ngyro) && isequal(C0.D.ie.Sa, Ci.D.ie.Sa));
x = S0.x;
s0 = p3n_sensors(S0.Ss, x, S0.f, 1, C0.D, C0.sc);
si = p3n_sensors(Si.Ss, x, S0.f, 1, Ci.D, Ci.sc);
w = sqrt(pw.imu.rate);
da = (pw.imu.acc.noise_density_max - pw.imu.acc.noise_density)*w*C0.D.Nacc(:, 1);
assert(max(abs(si.acc - s0.acc - da)) < 1e-12);
dg = (pw.imu.gyro.noise_density_max - pw.imu.gyro.noise_density)*w*C0.D.Ngyro(:, 1) + (Ci.D.ie.Sg - C0.D.ie.Sg)*x(11:13);
assert(max(abs(si.gyro - s0.gyro - dg)) < 1e-12 && isequaln(s0.zg, si.zg) && isequal(s0.head, si.head));

%% 4 tags
tdir = tempname();
mkdir(tdir);
T5 = s5_check('v5', tdir);
tg = {'cimu', 'cmas'};
for i = 1:2
    T = s5_check(tg{i}, tdir);
    assert(size(T, 1) == 1 + 139*5 && isequal(T(1, :), T5(1, :)), tg{i});
    assert(isequal(T(2:6, 3).', {'e2cm5', 'e0cm5', 'iaer1005', 'vb5', 'e0p_def'}));
end
T = s5_check('cdrag', tdir);
assert(size(T, 1) == 1 + 139*7 && isequal(T(1, :), T5(1, :)));
assert(isequal(T(2:8, 3).', {'e2cm5', 'e0cm5', 'e0cm5_pool', 'iaer1005', 'vb5', 'e0p_def', 'e0p_def_cm'}));
if exist('OCTAVE_VERSION', 'builtin')
    confirm_recursive_rmdir(false, 'local');
end
rmdir(tdir, 's');

%% 5 linear true drag
kd = p3n_condition('drag', pw);
assert(kd.mass == 1 && isequal(kd.imu, pw.imu) && strcmp(kd.drag_case, 'L') && isempty(a0.drag_case) && isempty(b0.drag_case));
cd1 = base;
cd1.cond = 'drag';
[Sd, Cd] = p3n_setup(pw, p3, mp, n3, seed, 'e2cm5', [], cd1);
assert(isequal(Cd.pl.D1, pw.drag.linear_fit.D1) && ~any(Cd.pl.D2(:)) && any(C0.pl.D2(:)) && ~isequal(Cd.pl.D1, C0.pl.D1));
assert(isequaln(rmfield(Cd.pl, {'D1', 'D2'}), rmfield(C0.pl, {'D1', 'D2'})) && isequaln(Cd.D, C0.D) && isequaln(Cd.sc.p, C0.sc.p), 'only the true drag differs');
assert(isequaln(Cd.pl_ctrl, C0.pl_ctrl) && isequaln(Cd.p, C0.p) && isequaln(Cd.n3, C0.n3) && isequaln(Sd.F.em, S0.F.em) && isequal(Sd.F.P, S0.F.P), 'the flyer or the controller was told');
disp('test_p3n_condition: ALL PASS');
