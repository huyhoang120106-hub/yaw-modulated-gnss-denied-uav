function out = s5_e3p_drag_diag()
%S5_E3P_DRAG_DIAG Diagnostic of T-e0p1 (B), not a stage result: does the e3p drag fusion identify the cross wind, in a straight flight and over a heading change?
%   Planted flight, no noise: constant ground velocity 8 m/s north, true wind (-3, 2) m/s, the PX4 drag law with BCOEF 15 kg/m^2 (both axes, MCOEF 0), the
%   attitude tilted so that the thrust balances the drag (as tests/test_e3p.m section 6), GNSS fixes with exact position and velocity, exact mag.
%   Case 'straight': yaw 0 for 150 s. Case 'turn': yaw 0 until 30 s, a smooth 90 degree yaw turn over 6 s (the vehicle yaws at constant
%   velocity, the body axes swap their role against the wind), 150 s in all. Prints the wind estimate every 15 s.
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
g = pw.g;
em = e3p_model(pw, c, p3, [0.2; -0.4; 0.1], n3.e3p, struct('drag_ctrl', 1, 'mcoef', 0));
em.bcoef = [15; 15];
ix = em.ix;
ge = em.ge;
be = round(pw.imu.rate/p3.baro.rate);
vt = [8; 0; 0];
wt = [-3; 2; 0];
pos0 = [5; -3; -40];
out = struct();
for cs = {'straight', 'turn'}
    turn = strcmp(cs{1}, 'turn');
    psi = @(t) turn*(pi/2)*min(max((t - 30)/6, 0), 1).^2.*(3 - 2*min(max((t - 30)/6, 0), 1));
    pose = @(t) tilt_for(psi(t), vt - wt, em, g);
    R0 = pose(0);
    acc0 = accel_for(R0, vt, wt, em, g);
    [x, P, s] = e3p_init(acc0, psi(0), pos0, -pos0(3), em);
    x(ix.nv) = vt;
    nk = round(150/dt);
    wlog = zeros(2, 10);
    for k = 1:nk
        t = k*dt;
        R = pose(t);
        sens = struct('t', t, 'k', k, 'gyro', body_rate(pose, t, R), 'acc', accel_for(R, vt, wt, em, g), 'head', psi(t), ...
            'zb', [], 'zg', [], 'zv', [], 'zm', R.'*p3.mag.B_ned);
        if mod(k, be) == 0
            sens.zb = -pos0(3);
        end
        if mod(k, ge) == 0
            sens.zg = pos0 + vt*t;
            sens.zv = vt;
        end
        [x, P, s] = e3p_step(x, P, s, sens, em);
        if mod(k, round(15/dt)) == 0
            j = k/round(15/dt);
            wlog(:, j) = x(ix.nw);
            fprintf('%-8s t %5.0f s: wind_hat (%.2f, %.2f)  std (%.2f, %.2f)  true (%.1f, %.1f)\n', cs{1}, t, x(ix.nw(1)), x(ix.nw(2)), ...
                sqrt(P(ix.w(1), ix.w(1))), sqrt(P(ix.w(2), ix.w(2))), wt(1), wt(2));
        end
    end
    out.(cs{1}) = wlog;
end
end

function w = body_rate(pose, t, R)
% body angular rate of the planted attitude history: vee(R' dR/dt) by a central difference (the tilt changes with the yaw turn, so it is not just the yaw rate)
h = 1e-3;
Rd = (pose(t + h) - pose(t - h))/(2*h);
S = R.'*Rd;
w = [S(3, 2); S(1, 3); S(2, 1)];
end

function R = tilt_for(psi, vrel, em, g)
% attitude Rz(psi) Ry(th) Rx(ph) with the thrust balancing the planted drag (|f| = g), by fixed-point iteration
Rz = [cos(psi), -sin(psi), 0; sin(psi), cos(psi), 0; 0, 0, 1];
R = Rz;
for it = 1:60
    vb = R.'*[vrel(1:2); 0];
    ad = -0.5*em.rho/15*norm(vb)*vb(1:2);
    u = [ad; -sqrt(g^2 - ad.'*ad)]/g;
    th = asin(u(1));
    ph = atan2(-u(2), -u(3));
    R = Rz*[cos(th), 0, sin(th); 0, 1, 0; -sin(th), 0, cos(th)]*[1, 0, 0; 0, cos(ph), -sin(ph); 0, sin(ph), cos(ph)];
end
end

function a = accel_for(R, vt, wt, em, g)
% specific force of the planted flight at constant velocity: body x, y = the drag, body z = the rest of 1 g
vb = R.'*(vt - wt);
ad = -0.5*em.rho/15*norm(vb)*vb(1:2);
a = [ad; -sqrt(g^2 - ad.'*ad)];
end
