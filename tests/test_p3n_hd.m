% TEST_P3N_HD The PX4 port with E2's heading sample, flyer 'e0p_def_hd' (analysis/staged/env/S78_criteria.md Section 19).
%   1  the configuration: one change to e0p_def, refused for every other base; only this flyer has em.R_hd and s.hd
%   2  one fusion equals PX4's scalar formula (level: H = 1 on the earth-frame z attitude error, both raw samples of the step averaged across +-pi); gate 2.6 sigma; reset after 1 s;
%      tilted: H is the numerical derivative of the 3-2-1 yaw (L38, PX4 v1.14.3)
%   3  heading only: the magnetometer sample has no effect at all, a yaw error of 0.3 rad is removed, tilt and velocity are not corrected by the heading in a level hover
%   4  the unchanged flyers: e0p_def and e0p_def_cm do not react to sens.head; a short closed-loop flight through a GNSS loss (mechanics only)
%   5  L38: a closed loop in strong synthetic wind that lost its attitude with the first yaw equation (tilt error 47 deg, 17 resets) keeps it
% Seed 92843 (dev block 92801-92850, mechanics only). Every section runs alone (L14, L22, L26).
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
ud = [0.2; -0.4; 0.1];                      % TEST ONLY
f0 = p3n_flyers('e0p_def', pw, p3);
f1 = p3n_flyers('e0p_def_hd', pw, p3);
em0 = e3p_model(pw, c, p3, ud, n3.e3p, f0.n3p_over);
em = e3p_model(pw, c, p3, ud, n3.e3p, f1.n3p_over);
ix = em.ix;
psi = 0.7;                                  % TEST ONLY: true yaw
pos = [10; 20; -30];
Rt = [cos(psi), -sin(psi), 0; sin(psi), cos(psi), 0; 0, 0, 1];
zmt = Rt.'*n3.e3p.mag_B_ned(:);             % uT, body frame
wrp = @(a) atan2(sin(a), cos(a));
pk = @(v, on) v(:, repmat(1, 1, on));       % a sample when on = 1, 3 x 0 (empty) when 0
% exact level hover: GNSS every em.ge samples when g_on, magnetometer dm added, heading psi + dh
mk = @(k, g_on, dh, dm) struct('t', k*dt, 'k', k, 'gyro', zeros(3, 1), 'acc', [0; 0; -pw.g], 'head', psi + dh, 'zb', -pos(3), ...
    'zg', pk(pos, double(g_on && mod(k, em.ge) == 0)), 'zv', pk(zeros(3, 1), double(g_on && mod(k, em.ge) == 0)), 'zm', zmt + dm);
yaw = @(x) atan2(2*(x(1)*x(4) + x(2)*x(3)), 1 - 2*(x(3)^2 + x(4)^2));
[xi, Pi_, si] = e3p_init([0; 0; -pw.g], psi, pos, -pos(3), em);

%% 1 configuration
assert(strcmp(f1.base, 'e0p_def') && f1.n3p_over.head_fuse && f1.n3p_over.drag_ctrl == 0);
g1 = rmfield(f1, {'base', 'name'});
g1.n3p_over = rmfield(g1.n3p_over, 'head_fuse');
assert(isequal(g1, rmfield(f0, 'name')));
no = {'e2cm5_hd', 'e0p_hd', 'e0cm5_hd', 'iaer1005_hd', 'vb5_hd', 'e0p_def_cm_hd'};
for i = 1:numel(no)
    id = 'none';
    try
        p3n_flyers(no{i}, pw, p3);
    catch err
        id = err.identifier;
    end
    assert(strcmp(id, 'p3n_flyers:name'), '%s: %s', no{i}, id);
end
F2 = c0_test_helper('flyer', 'e2cm5', pw, p3, c, n3, struct('acc', [0; 0; -p.g], 'head', 0, 'zb', 0, 'zg', [0; 0; 0]));
assert(abs(em.R_hd - max(F2.em.R_head/em.sub, 1e-4)) <= 1e-15 && em.hdg_gate == 2.6 && em.sub == 2, 'the noise E2 is given, two raw samples averaged');
assert(~isfield(em0, 'R_hd') && isequal(rmfield(em, 'R_hd'), em0));
[x0, P0, s0] = e3p_init([0; 0; -pw.g], psi, pos, -pos(3), em0);
assert(isequal(x0, xi) && isequal(P0, Pi_) && ~isfield(s0, 'hd') && isequal(rmfield(si, 'hd'), s0));

%% 2 one fusion, the gate, the reset
Pr = Pi_;
Pr(ix.th(3), ix.v(1)) = 1e-2;               % TEST ONLY: a correlation, so that the gain reaches a velocity
Pr(ix.v(1), ix.th(3)) = 1e-2;
em1 = em;
a = mk(1, false, 0.10, zeros(3, 1));
b = mk(2, false, 0.14, zeros(3, 1));
[x, P, s] = e3p_step(xi, Pr, si, a, em1);
[x2, P2, s2, info] = e3p_step(x, P, s, b, em1);
[xp, Pp] = e3p_pred(xi, Pr, zeros(3, 1), 2*[0; 0; -pw.g]*dt, em.dt, em);
H = zeros(1, ix.n);
H(ix.th(3)) = 1;
Sg = H*Pp*H.' + em.R_hd;
K = Pp*H.'/Sg;
assert(abs(info.hd.inn - (-0.12)) <= 1e-9 && abs(info.hd.tr - 0.12^2/(2.6^2*Sg)) <= 1e-9 && ~info.hd.rej && ~info.fused.mag && ~info.fused.dec);
assert(abs(wrp(yaw(x2) - psi) - K(ix.th(3))*0.12) <= 1e-9 && s2.hd.n_fused == 1);
assert(abs(x2(ix.nv(1)) - xp(ix.nv(1)) - K(ix.v(1))*0.12) <= 1e-9, 'the whole gain column is used');
% samples on both sides of +-pi average to pi, not to 0
[xw, Pw, sw] = e3p_init([0; 0; -pw.g], pi - 0.02, pos, -pos(3), em);
a.head = pi - 0.01;
b.head = -pi + 0.01;
[xw, Pw, sw] = e3p_step(xw, Pw, sw, a, em);
[~, ~, ~, iw] = e3p_step(xw, Pw, sw, b, em);
assert(abs(iw.hd.inn - (-0.02)) <= 1e-9);
% settled filter: the gate at 2.6 sigma of the innovation, then rejected samples for 1 s reset the yaw to the sample
x = xi; P = Pi_; s = si;
for k = 1:round(3/dt)
    [x, P, s] = e3p_step(x, P, s, mk(k, true, 0, zeros(3, 1)), em);
end
k0 = k;
sg = sqrt(P(ix.th(3), ix.th(3)) + em.R_hd);
rj = [0 0];
for i = 1:2
    d = (2.5 + 0.2*(i - 1))*sg*(1 + 1e-3);
    [xa, Pa, sa] = e3p_step(x, P, s, mk(k0 + 1, true, d, zeros(3, 1)), em);
    [~, ~, ~, ig] = e3p_step(xa, Pa, sa, mk(k0 + 2, true, d, zeros(3, 1)), em);
    rj(i) = ig.hd.rej;
end
assert(isequal(rj, [0 1]), 'gate at 2.6 sigma: %d %d', rj(1), rj(2));
kr = NaN;
for k = k0 + (1:round(1.5/dt))
    [x, P, s, ir] = e3p_step(x, P, s, mk(k, true, 0.5, zeros(3, 1)), em);
    if ir.stepped && ir.hd.reset
        kr = k;
        break;
    end
end
assert(~isnan(kr) && (kr - k0)*dt > 0.985 && (kr - k0)*dt <= 1.03 && abs(wrp(yaw(x) - psi - 0.5)) <= 1e-9 && s.hd.n_reset == 1);
assert(abs(P(ix.th(3), ix.th(3)) - em.R_hd) <= 1e-15 && nnz(P(ix.th(3), :)) == 1);
% tilted: the innovation variance and the correction follow the derivative of the 3-2-1 yaw, taken here by central differences
q0 = e3p_qmul([cos(psi/2); 0; 0; sin(psi/2)], e3p_qmul([cos(-0.35); 0; sin(-0.35); 0], [cos(0.15); sin(0.15); 0; 0]));     % TEST ONLY: pitch -40 deg, roll 17 deg
xt = xi;
xt(ix.nq) = q0;
fb = quat2rot_hamilton(q0).'*[0; 0; -pw.g];
Hn = zeros(1, ix.n);
for i = 1:3
    dq = zeros(ix.n, 1);
    dq(ix.th(i)) = 1e-6;
    Hn(ix.th(i)) = wrp(yaw(e3p_inject(xt, dq, ix)) - yaw(e3p_inject(xt, -dq, ix)))/2e-6;
end
assert(max(abs(Hn(ix.th(1:2)))) > 0.5, 'the test attitude couples tilt and yaw');
a = mk(1, false, 0, zeros(3, 1));
a.acc = fb;
a.head = yaw(xt) + 0.02;
b = a;
b.k = 2;
b.t = 2*dt;
[x, P, s] = e3p_step(xt, Pi_, si, a, em);
[x2, ~, s2, info] = e3p_step(x, P, s, b, em);
[xp, Pp] = e3p_pred(xt, Pi_, zeros(3, 1), 2*fb*dt, em.dt, em);
Sg = Hn*Pp*Hn.' + em.R_hd;
xe = e3p_inject(xp, Pp*Hn.'/Sg*0.02, ix);
assert(abs(info.hd.tr - 0.02^2/(2.6^2*Sg)) <= 1e-6*info.hd.tr && ~info.hd.rej && max(abs(x2(ix.nq) - xe(ix.nq))) <= 1e-8);
hx = c0_test_helper('flyer', 'e2cm5', pw, p3, c, n3, struct('acc', [0; 0; -p.g], 'head', 0, 'zb', 0, 'zg', [0; 0; 0]));
hx.x(hx.em.ix.nq) = q0;
[~, H3] = e3x_meas(hx.x, hx.em);
assert(max(abs(H3(3, hx.em.ix.th) - Hn(ix.th))) <= 1e-8, 'the same yaw Jacobian as E2, IAE and VB');
fprintf('test_p3n_hd 2: gain, wrap, gate, tilted Jacobian, reset after %.3f s\n', (kr - k0)*dt);

%% 3 heading only
rs = rand_stream(92843);
[x, P, s] = e3p_init([0; 0; -pw.g], psi + 0.3, pos, -pos(3), em);
xb = x; Pb = P; sb = s;
for k = 1:round(4/dt)
    [x, P, s, i1] = e3p_step(x, P, s, mk(k, true, 0, zeros(3, 1)), em);
    [xb, Pb, sb, i2] = e3p_step(xb, Pb, sb, mk(k, true, 0, 20*stream_randn(rs, 3, 1)), em);      % TEST ONLY: a useless magnetometer
end
assert(isequal(x, xb) && isequal(P, Pb) && ~i1.fused.mag && ~i2.fused.mag, 'the magnetometer sample must have no effect');
assert(abs(wrp(yaw(x) - psi)) <= 0.01 && sqrt(P(ix.th(3), ix.th(3))) <= 0.01);
% without GNSS, level hover: a wrong heading moves the yaw only (H has no tilt entry, the yaw is uncorrelated with tilt and velocity)
[x, P, s] = e3p_init([0; 0; -pw.g], psi, pos, -pos(3), em);
y = x; Q = P; t = s;
for k = 1:round(2/dt)
    [x, P, s] = e3p_step(x, P, s, mk(k, false, 0, zeros(3, 1)), em);
    [y, Q, t] = e3p_step(y, Q, t, mk(k, false, 0.05, zeros(3, 1)), em);
end
R1 = quat2rot_hamilton(x(ix.nq));
R2 = quat2rot_hamilton(y(ix.nq));
assert(abs(wrp(yaw(y) - yaw(x)) - 0.05) <= 5e-3 && norm(R1(3, :) - R2(3, :)) <= 1e-9 && norm(x(ix.nv) - y(ix.nv)) <= 1e-9);

%% 4 the unchanged flyers, a short closed loop
[x, P, s] = e3p_init([0; 0; -pw.g], psi, pos, -pos(3), em0);
y = x; Q = P; t = s;
for k = 1:round(1/dt)
    [x, P, s] = e3p_step(x, P, s, mk(k, true, 0, zeros(3, 1)), em0);
    [y, Q, t] = e3p_step(y, Q, t, mk(k, true, 1.0, zeros(3, 1)), em0);
end
assert(isequal(x, y) && isequal(P, Q) && isequal(s, t), 'e0p_def reads the heading at its build only');
wind = struct('mean', [3; 1; 0], 'sigma_u', 1);       % TEST ONLY
cfg = struct('mode', 'flyer', 'c', c, 'T_draw', 60, 'wind', wind, 'wind_nom', struct('mean', [3; 1; 0], 'sigma', 1), 'truth_drag', 'mp', 'pre_fig8', true, 't_loss', 8);
[S, C] = p3n_setup(pw, p3, mp, n3, 92843, 'e0p_def_hd', [], cfg);
assert(strcmp(S.F.kind, 'e3p') && isfield(S.F.em, 'R_hd') && ~isfield(C.sc, 'mag_clean'));
S = p3n_advance(S, round(20/dt), C);
nl_ = S.ntr;
eL = sqrt(sum((S.tr.pf(:, 1:nl_) - S.tr.p(:, 1:nl_)).^2, 1));
h = S.F.s.hd;
fprintf('test_p3n_hd 4: 20 s flown, loss at 8 s: position error %.2f m at the loss; heading fused %d, rejected %d, resets %d\n', eL(9), h.n_fused, h.n_rej, h.n_reset);
assert(all(isfinite(eL)) && ~S.out && eL(9) <= 10 && h.n_fused + h.n_rej == round(20/dt)/em.sub && h.n_rej <= 0.03*h.n_fused && h.n_reset == 0);
lg = p3n_flyer_log(S.F);
assert(all(size(lg.Pp) == [3 3]));

%% 5 the closed loop that lost its attitude (L38)
wm = 13*[-1; 0; 0];                                    % TEST ONLY: strong mean wind and gusts
cfg = struct('mode', 'flyer', 'c', c, 'T_draw', 35, 'wind', struct('mean', wm, 'sigma_u', 1.5), 'wind_nom', struct('mean', wm, 'sigma', 1.5), 'truth_drag', 'mp', 'pre_fig8', true, 't_loss', 33);
[S, C] = p3n_setup(pw, p3, mp, n3, 92817, 'e0p_def_hd', [], cfg);
et = 0;
for k = 40:40:round(15/dt)
    S = p3n_advance(S, k, C);
    Da = quat2rot_hamilton(S.x(7:10))*quat2rot_hamilton(S.F.x(ix.nq)).';
    et = max(et, 0.5*norm([Da(3, 2) - Da(2, 3); Da(1, 3) - Da(3, 1)]));
end
fprintf('test_p3n_hd 5: 15 s in strong wind: tilt error at most %.1f deg, heading resets %d\n', et*180/pi, S.F.s.hd.n_reset);
assert(et <= 8*pi/180 && S.F.s.hd.n_reset == 0 && S.F.s.hd.n_reset_g == 0);
disp('test_p3n_hd: ALL PASS');
