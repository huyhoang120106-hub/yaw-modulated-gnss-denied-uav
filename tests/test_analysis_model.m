% TEST_ANALYSIS_MODEL Script-based matlab.unittest tests for the Phase 1 model in analysis/.
% Run: addpath('checks'); add_project_paths; runtests('tests/test_analysis_model.m')
% (GNU Octave: run('tests/test_analysis_model.m') after add_project_paths.)
% Each section is one test and uses only the variables defined above the first section.

p = params_default();
mdl = obs_model_params(p);

%% Hamilton product and rotation matrix conventions
q = [0.9; 0.1; -0.3; 0.2];
q = q/norm(q);
qi = [q(1); -q(2:4)];
assert(norm(quat_mult(q, qi) - [1; 0; 0; 0]) < 1e-14);
R = quat2rot_hamilton(q);
assert(norm(R.'*R - eye(3)) < 1e-14 && abs(det(R) - 1) < 1e-14);
v = [0.3; -1.2; 2.0];
qv = quat_mult(quat_mult(q, [0; v]), qi);
assert(norm(qv(2:4) - R*v) < 1e-14);
a = 0.7;
Rz = [cos(a), -sin(a), 0; sin(a), cos(a), 0; 0, 0, 1];
assert(norm(quat2rot_hamilton([cos(a/2); 0; 0; sin(a/2)]) - Rz) < 1e-14);
assert(norm(rot2quat_hamilton(R) - q) < 1e-12);
assert(norm(quat2rot_hamilton(2*q) - R) < 1e-14);
assert(norm(quat2rot_hamilton(q, false) - R) < 1e-14);

%% Drag opposes the air-relative velocity; d0 adds a constant body force
R = quat2rot_hamilton([0.95; 0.05; 0.1; 0.28]/norm([0.95; 0.05; 0.1; 0.28]));
dv = [2; -5; 1];
fd = obs_drag(R, dv, mdl);
assert(fd.'*(R.'*dv) < 0);
vr = R.'*dv;
assert(norm(fd + p.drag.D2*norm(vr)*vr) < 1e-14);
mdl0 = mdl;
mdl0.d0 = [0.4; -0.2; 0.1];
assert(norm(obs_drag(R, dv, mdl0) - fd + mdl0.d0) < 1e-14);
mdl1 = mdl;
mdl1.D1 = p.drag.linear_fit.D1;
mdl1.D2 = p.drag.linear_fit.D2;
assert(norm(obs_drag(R, dv, mdl1) + p.drag.linear_fit.D1*vr) < 1e-14);

%% Trim tilt depends on the heading only when the horizontal drag is asymmetric
w = p.analysis.x0.w;
tilt = zeros(3, 2);
for k = 1:3
    mk = mdl;
    mk.d0 = p.analysis.drag(k).d0;
    mk.D1 = p.analysis.drag(k).D1;
    mk.D2 = p.analysis.drag(k).D2;
    for j = 1:2
        R = obs_trim_attitude(mk, w, 0.3 + 1.1*(j - 1), 1e-15, 5000);
        tilt(k, j) = acos(R(3, 3));
    end
end
assert(abs(tilt(2, 1) - tilt(2, 2)) < 1e-12);
assert(abs(tilt(1, 1) - tilt(1, 2)) > 1e-4 && abs(tilt(3, 1) - tilt(3, 2)) > 1e-4);

%% Hover trim is an equilibrium
w = p.analysis.x0.w;
[R, T, it, res] = obs_trim_attitude(mdl, w, 0.8, 1e-15, 5000);
x = [zeros(3, 1); zeros(3, 1); rot2quat_hamilton(R); zeros(9, 1)];
x(17:19) = w;
u.omega_m = zeros(3, 1);
u.T = T;
xdot = obs_f(x, u, mdl);
assert(res < 1e-12 && norm(xdot(4:6)) < 1e-12 && it < 5000);
assert(T > p.uav.m*p.g && acos(R(3,3)) < pi/6);
% At hover the accelerometer reads minus gravity in the body frame.
y = obs_h(x, u, mdl, {'acc'});
assert(norm(y - R.'*[0; 0; -p.g]) < 1e-12);

%% Symbolic and numeric models agree on the unit sphere
x = [1; 2; -3; 0.4; -0.2; 0.1; [0.9; 0.1; -0.3; 0.2]/norm([0.9; 0.1; -0.3; 0.2]); ...
     0.02; -0.01; 0.03; 0.004; -0.002; 0.001; 5; 2; 1];
u.omega_m = [1; -2; 30]/100;
u.T = 80;
us.omega_m = sym([1; -2; 30])/100;
us.T = sym(80);
xs = sym('x', [19 1]);
mdl_s = obs_model_params(p, true);
fs = double(subs(obs_f(xs, us, mdl_s), xs, vpa(x, 40)));
hs = double(subs(obs_h(xs, us, mdl_s, {'gps', 'baro', 'acc', 'mag', 'qnorm'}), xs, vpa(x, 40)));
assert(norm(fs - obs_f(x, u, mdl)) < 1e-10);
assert(norm(hs - obs_h(x, u, mdl, {'gps', 'baro', 'acc', 'mag', 'qnorm'})) < 1e-10);

%% Yaw sweep profile reaches +/-amp and returns after 4*amp/rate
amp = pi;
rate = 30*pi/180;
[p1, d1] = obs_yaw_profile(amp/rate, 0.2, amp, rate);
[p3, d3] = obs_yaw_profile(3*amp/rate, 0.2, amp, rate);
[p4, ~] = obs_yaw_profile(4*amp/rate - 1e-9, 0.2, amp, rate);
assert(abs(p1 - (0.2 + amp)) < 1e-9 && abs(p3 - (0.2 - amp)) < 1e-9 && abs(p4 - 0.2) < 1e-8);
assert(d1 == rate && d3 == -rate);
[pf, df] = obs_yaw_profile(5, 0.2, 0, rate);
assert(pf == 0.2 && df == 0);

%% Null-space summary recognises the absolute directions
names = obs_state_names();
N = zeros(19, 2);
N(strcmp(names, 'p_N'), 1) = 1;
N([find(strcmp(names, 'v_E')), find(strcmp(names, 'w_E'))], 2) = 1/sqrt(2);
s = obs_null_summary(N, 1e-6);
assert(s.only_absolute && ~s.ba_involved && s.dim == 2);
N(:, 2) = 0;
N(strcmp(names, 'ba_x'), 2) = 0.6;
N(strcmp(names, 'w_N'), 2) = 0.8;
s = obs_null_summary(N, 1e-6);
assert(~s.only_absolute && s.ba_involved && numel(s.lines) == 1);
