% TEST_P3D_STEP1 Script-based matlab.unittest tests for the Phase 3D truth (Step 1).
% Run: addpath('checks'); add_project_paths; runtests('tests/test_p3d_step1.m')
% (GNU Octave: run('tests/test_p3d_step1.m') after add_project_paths.)
% Each section is one test and uses only the variables defined above the first section.

root = add_project_paths();
addpath(fullfile(root, 'experiments', 'p3d'));
p = params_default();
p3 = p3_params(p);
sk = p3.plat(1);
ir = p3.plat(2);

%% Every value of p3_params cites a source
[untagged, n_values] = param_source_tags(fullfile(root, 'config', 'p3_params.m'));
assert(isempty(untagged), strjoin(untagged, '; '));
assert(n_values >= 60);

%% Mixer and forces: hover specific force, free fall, pitch and yaw moment signs
for pl = [sk, ir]
    [x, w] = p3_trim(pl, p.g);
    [xd, f] = p3_deriv(x, w, zeros(3, 1), pl, p.g);
    assert(norm(f - [0; 0; -p.g]) < 1e-9 && norm(xd(4:6)) < 1e-9 && norm(xd(11:13)) < 1e-9);
    x0 = x;
    x0(14:17) = 0;
    xd = p3_deriv(x0, zeros(4, 1), zeros(3, 1), pl, p.g);
    assert(norm(xd(4:6) - [0; 0; p.g]) < 1e-12);
    x1 = x;
    x1(14:17) = w.*[1.01; 1; 1.01; 1];         % front rotors (1, 3) faster: nose up
    xd = p3_deriv(x1, x1(14:17), zeros(3, 1), pl, p.g);
    assert(xd(12) > 0 && abs(xd(11)) < 1e-6*abs(xd(12)));
    x1(14:17) = w.*[1.01; 1.01; 1; 1];         % counter-clockwise rotors faster: yaw torque > 0
    xd = p3_deriv(x1, x1(14:17), zeros(3, 1), pl, p.g);
    assert(xd(13) > 0);
end

%% Drag opposes the air-relative velocity; the wind trim tilts into the wind
x = p3_trim(sk, p.g);
x(4:6) = [5; 0; 0];
[~, f] = p3_deriv(x, x(14:17), zeros(3, 1), sk, p.g);
assert(f(1) < 0 && abs(f(2)) < 1e-12);
[xw, ww] = p3_trim(sk, p.g, [7; 0; 0], 0);
R = quat2rot_hamilton(xw(7:10));
assert(R(1, 3) > 0 && all(ww > 0));            % the wind pushes North: thrust -T R(:, 3) leans South
xd = p3_deriv(xw, ww, [7; 0; 0], sk, p.g);
assert(norm(xd(4:6)) < 1e-6 && norm(xd(11:13)) < 1e-9);

%% Quaternion kinematics: a constant body rate rotates by |omega| t about its axis
pl = sk;
pl.kT = 0;
pl.kQ = 0;
x = [zeros(6, 1); 1; 0; 0; 0; 0.3; -0.2; 0.5; zeros(4, 1)];
for k = 1:1000
    x = p3_truth_step(x, zeros(4, 1), zeros(3, 1), setfield(pl, 'J', eye(3)), p.g, 1e-3);
end
om = [0.3; -0.2; 0.5];
th = norm(om);
qe = [cos(th/2); sin(th/2)*om/th];
assert(norm(x(7:10) - qe) < 1e-9);

%% Dryden: stationary variance sigma^2 on every axis, PSD integrates to sigma^2
wd = p3.wind;
for V = [2 7]
    D = dryden3_disc(V, 0.05, wd);
    P = zeros(5);
    for k = 1:100000
        P = D.Phi*P*D.Phi.' + D.L*D.L.';
    end
    v = diag(D.C*P*D.C.');
    assert(max(abs(v.'./[wd.sigma_u, wd.sigma_v, wd.sigma_w].^2 - 1)) < 1e-6);
    f = logspace(-6, 3, 200000);
    names = {'u', 'v', 'w'};
    Ls = [wd.L_u, wd.L_v, wd.L_w];
    sg = [wd.sigma_u, wd.sigma_v, wd.sigma_w];
    for a = 1:3
        S = dryden3_psd(f, V, sg(a), Ls(a), names{a});
        assert(abs(trapz(f, S)/sg(a)^2 - 1) < 2e-3);
    end
end
assert(abs(wd.sigma_w/wd.sigma_u - (0.177 + 0.000823*p.wind.altitude)^0.4) < 1e-12 && wd.L_w == p.wind.altitude);

%% Sensors: error-free models return the truth; magnetometer disturbances add as modelled
D = p3_draw_run(p, p3, 80001, 1);
D0 = D;
D0.ie = structfun(@(v) 0*v, D.ie, 'UniformOutput', false);
D0.Ngyro(:) = 0;
D0.Nacc(:) = 0;
D0.Nmag(:) = 0;
[g, a] = p3_imu([0.1; 0.2; 0.3], [1; 2; -9], 5, zeros(3, 1), D0, 1, p, p3);
assert(norm(g - [0.1; 0.2; 0.3]) < 1e-15 && norm(a - [1; 2; -9]) < 1e-15);
R = quat2rot_hamilton([cos(0.2); 0; 0; sin(0.2)]);
w = [400; 410; 405; 395];
D0.S_si = zeros(3);
D0.b_hi = zeros(3, 1);
D0.k_mc = zeros(3, 1);
assert(norm(p3_mag(R, w, w, D0, 1, p, p3) - R.'*p.mag.B_ned(:)) < 1e-15);
D0.k_mc = [0.01; 0; 0];
assert(norm(p3_mag(R, 2*w, w, D0, 1, p, p3) - R.'*p.mag.B_ned(:) - [0.04; 0; 0]) < 1e-15);
D1 = p3_draw_run(p, p3, 80001, 1);
assert(isequal(D, D1) && D.t_loss >= p3.loss.range(1) && D.t_loss <= p3.loss.range(2));
assert(isequal(D.S_si, D.S_si.') && size(D.Ngust, 1) == 5 && size(D.Ngust, 2) == round(1/p.sim.dt_truth));
D2 = p3_draw_run(p, p3, 80002, []);
assert(abs(D2.T - D2.t_loss - p3.loss.outage) < 1e-12);
