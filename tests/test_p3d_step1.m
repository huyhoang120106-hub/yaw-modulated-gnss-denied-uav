% TEST_P3D_STEP1 Script-based matlab.unittest tests for the Phase 3D truth (Step 1).
% Run: addpath('checks'); add_project_paths; runtests('tests/test_p3d_step1.m')
% (GNU Octave: run('tests/test_p3d_step1.m') after add_project_paths.)
% Each section is one test and uses only the variables defined above the first section.

root = add_project_paths();
addpath(fullfile(root, 'experiments', 'p3d'));
p = params_default();
p3 = p3_params(p);
ir = p3.plat(3);
sk = p3.plat(1);

%% Every value of p3_params carries one class tag; none is ASSUMPTION or NO_SOURCE
[bad, n_values] = p3_param_classes(fullfile(root, 'config', 'p3_params.m'));
assert(isempty(bad), strjoin(bad, '; '));
assert(n_values >= 80);
txt = fileread(fullfile(root, 'config', 'p3_params.m'));
assert(isempty(strfind(txt, 'ASSUMPTION')) && isempty(strfind(txt, 'NO_SOURCE')));
assert(isequal({p3.plat.name}, {'SK8-X', 'SK8-+', 'Iris'}) && ~isfield(p3.sk8, 'status'));
g = p3.gnss;
assert(abs(g.sigma_h^2 + g.white^2 - (g.cep/1.1774)^2) < 1e-3 && abs(g.sigma_tot - 2.1233) < 1e-4);

%% Mixer and forces: hover specific force, free fall, pitch and yaw moment signs
[x, w] = p3_trim(ir, p.g);
[xd, f] = p3_deriv(x, w, zeros(3, 1), ir, p.g);
assert(norm(f - [0; 0; -p.g]) < 1e-9 && norm(xd(4:6)) < 1e-9 && norm(xd(11:13)) < 1e-9);
x0 = x;
x0(14:17) = 0;
xd = p3_deriv(x0, zeros(4, 1), zeros(3, 1), ir, p.g);
assert(norm(xd(4:6) - [0; 0; p.g]) < 1e-12);
x1 = x;
x1(14:17) = w.*[1.01; 1; 1.01; 1];             % front rotors (1, 3) faster: nose up
xd = p3_deriv(x1, x1(14:17), zeros(3, 1), ir, p.g);
assert(xd(12) > 0);
x1(14:17) = w.*[1.01; 1.01; 1; 1];             % counter-clockwise rotors faster: yaw torque > 0
xd = p3_deriv(x1, x1(14:17), zeros(3, 1), ir, p.g);
assert(xd(13) > 0);

%% SK8 rotors: T-Motor table rows reproduced, Om^2 outside, throttle map, hover inside the table
tb = sk.tab;
[T, Q, c] = p3_rotor(tb.w(:), sk);
assert(norm(T - tb.T(:)) < 1e-12 && norm(Q - tb.Q(:)) < 1e-12 && abs(c(end) - 1) < 1e-12);
assert(abs(tb.T(9)/p.g - 1.975) < 1e-12 && abs(tb.w(9) - 3705*pi/30) < 1e-12);   % 56% row: 1975 g, 3705 rpm
[T, Q, c] = p3_rotor(0.5*tb.w(1), sk);
assert(abs(T - tb.T(1)/4) < 1e-12 && abs(Q - tb.Q(1)/4) < 1e-12 && abs(c - tb.I(1)/tb.I(end)/4) < 1e-12);
assert(norm(p3_throttle([0; 0.2; 0.56; 1], sk) - [0; tb.w(1)/2; tb.w(9); tb.w(end)]) < 1e-9);
for i = 1:2
    [x, w, u] = p3_trim(p3.plat(i), p.g);
    [T, Q] = p3_rotor(w, p3.plat(i));
    assert(norm(T - sk.m*p.g/4) < 1e-9 && all(u > 0.56 & u < 0.58) && norm(p3_throttle(u, sk) - w) < 1e-9);
    assert(all(Q./T > 0.017 & Q./T < 0.019));   % yaw-torque / thrust near hover from the table
    xd = p3_deriv(x, w, zeros(3, 1), p3.plat(i), p.g);
    assert(norm(xd(4:6)) < 1e-9 && norm(xd(11:13)) < 1e-9);
end
x1 = x;
x1(14:17) = w.*[1.01; 1.01; 1; 1];             % counter-clockwise rotors faster: yaw torque > 0
xd = p3_deriv(x1, x1(14:17), zeros(3, 1), p3.plat(2), p.g);
assert(xd(13) > 0 && abs(xd(11)) < 1e-9);       % +: rotors 1, 2 on the y axis, opposite: no roll

%% Drag opposes the air-relative velocity; the wind trim leans the thrust into the wind
x = p3_trim(ir, p.g);
x(4:6) = [5; 0; 0];
[~, f] = p3_deriv(x, x(14:17), zeros(3, 1), ir, p.g);
assert(f(1) < 0 && abs(f(2)) < 1e-12);
[xw, ww] = p3_trim(ir, p.g, [7; 0; 0], 0);
R = quat2rot_hamilton(xw(7:10));
assert(R(1, 3) > 0 && all(ww > 0));            % the wind pushes North: thrust -T R(:, 3) leans South
xd = p3_deriv(xw, ww, [7; 0; 0], ir, p.g);
assert(norm(xd(4:6)) < 1e-6 && norm(xd(11:13)) < 1e-9);

%% Quaternion kinematics: a constant body rate rotates by |omega| t about its axis
pl = ir;
pl.kT = 0;
pl.kQ = 0;
pl.J = eye(3);
x = [zeros(6, 1); 1; 0; 0; 0; 0.3; -0.2; 0.5; zeros(4, 1)];
for k = 1:1000
    x = p3_truth_step(x, zeros(4, 1), zeros(3, 1), pl, p.g, 1e-3);
end
om = [0.3; -0.2; 0.5];
th = norm(om);
assert(norm(x(7:10) - [cos(th/2); sin(th/2)*om/th]) < 1e-9);

%% Dryden: stationary variance sigma^2 on every axis, PSD integrates to sigma^2
wd = p3.wind;
names = {'u', 'v', 'w'};
Ls = [wd.L_u, wd.L_v, wd.L_w];
sg = [wd.sigma_u, wd.sigma_v, wd.sigma_w];
for V = [2 7]
    D = dryden3_disc(V, 0.05, wd);
    P = zeros(5);
    for k = 1:100000
        P = D.Phi*P*D.Phi.' + D.L*D.L.';
    end
    assert(max(abs(diag(D.C*P*D.C.')./sg(:).^2 - 1)) < 1e-6);
    f = logspace(-6, 3, 200000);
    for a = 1:3
        assert(abs(trapz(f, dryden3_psd(f, V, sg(a), Ls(a), names{a}))/sg(a)^2 - 1) < 2e-3);
    end
end
assert(abs(wd.sigma_w/wd.sigma_u - (0.177 + 0.000823*wd.altitude)^0.4) < 1e-12 && wd.L_w == wd.altitude);
q = p3_wind_case(p3, [3 3 1 3 1]);
assert(abs(norm(q.wind.mean) - 8.49) < 1e-12 && q.wind.sigma_u == 0.5 && q.wind.altitude == 50 && q.wind.V_min == 1);

%% Dryden: spatial state (D.C, D.P0 independent of V), time-domain discretization at constant V
wd = p3.wind;
Ls = [wd.L_u, wd.L_v, wd.L_w];
sg = [wd.sigma_u, wd.sigma_v, wd.sigma_w];
dt = 0.01;
Da = dryden3_disc(2, dt, wd);
for V = [2 7]
    D = dryden3_disc(V, dt, wd);
    % (a) the gust read-out and stationary covariance of the state do not depend on V
    assert(isequal(D.C, Da.C) && isequal(D.P0, Da.P0));
    assert(norm(D.Phi*D.P0*D.Phi.' + D.L*D.L.' - D.P0) < 1e-9*norm(D.P0));
    assert(max(abs(diag(D.C*D.P0*D.C.')./sg(:).^2 - 1)) < 1e-9);
    % (b) previous time-domain discretization, T = L/V, output C = [1/T^2, sqrt(3)/T]
    Phit = zeros(5);
    Qt = zeros(5);
    Ct = zeros(3, 5);
    k = 0;
    for a = 1:3
        T = Ls(a)/V;
        if a == 1
            A = -1/T;
            B = 1;
            C = 1;
        else
            A = [0, 1; -1/T^2, -2/T];
            B = [0; 1];
            C = [1/T^2, sqrt(3)/T];
        end
        n = numel(B);
        P = reshape(-(kron(eye(n), A) + kron(A, eye(n)))\reshape(B*B.', [], 1), n, n);
        qv = sg(a)^2/(C*P*C.');
        M = expm([-A, qv*(B*B.'); zeros(n), A.']*dt);
        ix = k + (1:n);
        Phit(ix, ix) = M(n + 1:end, n + 1:end).';
        Qt(ix, ix) = Phit(ix, ix)*M(1:n, n + 1:end);
        Ct(a, ix) = C;
        k = k + n;
    end
    Qt = (Qt + Qt.')/2;
    Pt = reshape((eye(25) - kron(Phit, Phit))\Qt(:), 5, 5);
    for lag = [0 1 10 100 1000 10000]
        ct = Ct*Phit^lag*Pt*Ct.';
        cs = D.C*D.Phi^lag*D.P0*D.C.';
        assert(norm(cs - ct) < 1e-6*max(sg)^2, sprintf('V = %g, lag %d: %g', V, lag, norm(cs - ct)));
    end
end

%% Sensors: IMU without errors returns the truth; magnetometer quantized, linear interference
D = p3_draw_run(p, p3, 80001, 1);
D0 = D;
D0.ie = structfun(@(v) 0*v, D.ie, 'UniformOutput', false);
D0.Ngyro(:) = 0;
D0.Nacc(:) = 0;
[g, a] = p3_imu([0.1; 0.2; 0.3], [1; 2; -9], 0.5, zeros(3, 1), D0, 1, p, p3);
assert(norm(g - [0.1; 0.2; 0.3]) < 1e-15 && norm(a - [1; 2; -9]) < 1e-15);
R = quat2rot_hamilton([cos(0.2); 0; 0; sin(0.2)]);
D0.S_si = zeros(3);
D0.b_hi = zeros(3, 1);
D0.k_mc = [3; 0; 0];
[m, m0] = p3_mag(R, 0.5, D0, p3);
assert(norm(m0 - R.'*p3.mag.B_ned - [1.5; 0; 0]) < 1e-12);
assert(all(abs(m/p3.mag.lsb - round(m/p3.mag.lsb)) < 1e-12) && all(abs(m - m0) <= p3.mag.lsb/2 + 1e-12));
assert(abs(norm(D.k_mc) - 0.30*p3.mag.B) < 1e-12 && all(abs(D.b_hi) <= p3.mag.hard_true) && abs(D.b_baro) <= p3.baro.bias_pa);
D1 = p3_draw_run(p, p3, 80001, 1);
assert(isequal(D, D1) && D.t_loss >= p3.loss.range(1) && D.t_loss <= p3.loss.range(2));
assert(isequal(D.S_si, D.S_si.') && size(D.Ngust, 1) == 5 && size(D.Ngust, 2) == round(1/p.sim.dt_truth));
D2 = p3_draw_run(p, p3, 80002, []);
assert(abs(D2.T - D2.t_loss - p3.loss.outage) < 1e-12);
