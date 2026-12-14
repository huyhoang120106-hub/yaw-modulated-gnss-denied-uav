% TEST_E3X Stage S5, ticket T-E: e3x, the extended E0-3D core (S5_design.md Section 4).
%   J  F (rows v, th) and H vs central differences, mixed drag (D1 ~= 0, d0 ~= 0), vertical mean wind slot (wz ~= 0)
%   E  every extension off: e3x equals E3_EKF_STEP (<= 1e-10), state 39 stays 0
%   I  kd_meas 'inflate': R += H_kd P_kd H_kd', kd columns of H zero
%   Q  Q blocks follow em.sig_h, tau_h, q_wbar, sig_v, tau_v, q_wz set between two steps
% Random draws: dev block 92801-92850 (S5 unit and mechanics checks only; 92801-92804 used by the other S5 tests,
% this file takes 92805-92807). No flight.
root = add_project_paths();
for d = {'wpr', 'wpn', 'p3d'}
    addpath(fullfile(root, 'experiments', d{1}));
end
p = params_default();
c = sk8_px4_params(p);
pw = wpn_sk8px4(p, wpr_params(p), c, 'WORST');
p3 = p3_sk8px4(p3_params(pw), c);
em3 = e3_model(pw, c, p3, [0.3; -0.5; 0.8], [0.2; -0.1], [6; 3; 0], 1.5);
n3 = p3n_params(pw, p3);
n3e = n3.e3x;                              % the estimator side gets only this substruct
em0 = e3x_model(pw, c, p3, [0.3; -0.5; 0.8], [0.2; -0.1], [6; 3; 0], 1.5, n3e);
ix = em0.ix;
% a struct with NO truth_drag field is enough to build the model, and it is the same model
n3x = rmfield(n3, 'truth_drag');
assert(~isfield(n3x, 'truth_drag'));
emx = e3x_model(pw, c, p3, [0.3; -0.5; 0.8], [0.2; -0.1], [6; 3; 0], 1.5, n3x.e3x);
assert(isequal(emx, em0));
% optional flyer configuration is the 9th argument
emf = e3x_model(pw, c, p3, [0.3; -0.5; 0.8], [0.2; -0.1], [6; 3; 0], 1.5, n3e, struct('q_wz', 0.02));
assert(emf.q_wz == 0.02 && em0.q_wz == 0);
assert(ix.n == 39 && ix.wz == 39 && ix.nwz == 40 && isequal(ix.nrest, em3.ix.nrest));
% The setup that several sections share (every %% section runs alone under runtests, bug L14): the mixed-drag model of J and
% the init, the 10 s e3x / E3_EKF_STEP run of E and its end state (xb, Pb), read by I, Q and D2.
emJ = em0;
emJ.dm.D1 = diag([0.3 0.25 0.3]);          % TEST ONLY (the value of the ticket)
emJ.dm.d0 = [0.05; -0.04; 0.02];           % TEST ONLY
rs = rand_stream(92806);
acc0 = [0.6; -0.3; -p.g] + 0.02*stream_randn(rs, 3, 1);
head0 = 0.4;
zg0 = [10; 5; -30];
zb0 = 30;
[x3, P3] = e3_init(acc0, head0, zb0, zg0, em3);
[x0, P0] = e3x_init(acc0, head0, zb0, zg0, em0);
n_step = 2000;
k_gnss = 40;
k_baro = 10;
xa = x3;
Pa = P3;
xb = x0;
Pb = P0;
emE = em0;
emE.R_acc = [em3.R_acc; em3.R_acc];
emE.kd_meas = 'schmidt';
emE.q_wz = 0;
for k = 1:n_step
    gyro = [0.01; -0.02; 0.03] + 0.005*stream_randn(rs, 3, 1);
    acc = [0.6; -0.3; -p.g] + 0.05*stream_randn(rs, 3, 1);
    head = head0 + 0.01*stream_randn(rs, 1, 1);
    zb = [];
    zg = [];
    if mod(k, k_baro) == 0
        zb = zb0 + 0.2*stream_randn(rs, 1, 1);
    end
    if mod(k, k_gnss) == 0
        zg = zg0 + 0.3*stream_randn(rs, 3, 1);
    end
    [xa, Pa] = e3_ekf_step(xa, Pa, gyro, acc, head, zb, zg, em3);
    [xb, Pb] = e3x_step(xb, Pb, gyro, acc, head, zb, zg, emE);
end
rs = rand_stream(92807);
gyro = [0.01; -0.02; 0.03];
acc = [0.6; -0.3; -p.g] + 0.05*stream_randn(rs, 3, 1);

%% J: Jacobians vs central differences (TEST ONLY values: D1, d0, wz)
rs = rand_stream(92805);
emax = 0;
for trial = 1:20
    u = stream_randn(rs, 40, 1);
    x = zeros(40, 1);
    x(1:3) = 10*u(1:3);
    x(4:6) = [5; 0; 0] + u(4:6);
    q = [1; 0.15*u(7:9)];
    x(7:10) = q/norm(q);
    r = 0.02*u(11:39);
    r(7:8) = [-6; -3] + u(17:18);
    r(9:11) = 0.5*u(19:21);
    r(19:21) = 1 + 0.1*u(29:31);
    x(11:39) = r;
    x(ix.nwz) = 0.5*u(40);                 % wz ~= 0
    gyro = 0.3*stream_randn(rs, 3, 1);
    acc = [0.5; -0.3; -9.9] + 0.1*stream_randn(rs, 3, 1);
    [F, a0, om0] = e3x_dyn(x, gyro, acc, emJ);
    [h0, H] = e3x_meas(x, emJ);
    assert(isequal(size(F), [39 39]) && isequal(size(H), [3 39]));
    ep = 1e-6;
    for j = 1:ix.n
        dxp = zeros(ix.n, 1);
        dxp(j) = ep;
        xp = x;
        xm = x;
        for sg = [1 -1]
            d = sg*dxp;
            xi = x;
            xi(1:6) = xi(1:6) + d(1:6);
            th = d(7:9);
            an = norm(th);
            dq = [1; 0; 0; 0];
            if an > 0
                dq = [cos(an/2); sin(an/2)*th/an];
            end
            q0 = x(7:10);
            xi(7:10) = [dq(1)*q0(1) - dq(2:4).'*q0(2:4); dq(1)*q0(2:4) + q0(1)*dq(2:4) + cross(dq(2:4), q0(2:4))];
            xi(11:39) = xi(11:39) + d(10:38);
            xi(ix.nwz) = xi(ix.nwz) + d(ix.wz);
            if sg > 0
                xp = xi;
            else
                xm = xi;
            end
        end
        [~, ap, omp] = e3x_dyn(xp, gyro, acc, emJ);
        [~, am, omm] = e3x_dyn(xm, gyro, acc, emJ);
        Rh = quat2rot_hamilton(x(7:10));
        dv = (ap - am)/(2*ep);
        dth = Rh*(omp - omm)/(2*ep);
        hp = e3x_meas(xp, emJ);
        hm = e3x_meas(xm, emJ);
        dh = (hp - hm)/(2*ep);
        dh(3) = mod(hp(3) - hm(3) + pi, 2*pi) - pi;
        dh(3) = dh(3)/(2*ep);
        an = [F(ix.v, j); F(ix.th, j); H(:, j)];
        nm = [dv; dth; dh];
        sc = max(1, max(abs(an)));
        emax = max(emax, max(abs(an - nm))/sc);
    end
end
fprintf('test_e3x J: max relative Jacobian error %.2e\n', emax);
assert(emax <= 1e-4);
% drag Jacobians directly: Ab = d fd / d vb, Fkd = d fd / d kd by central differences
Rd = quat2rot_hamilton([0.97; 0.1; -0.15; 0.12]/norm([0.97; 0.1; -0.15; 0.12]));
w3 = [-6; -3; 0.4];
v0 = [5; -1; 0.3];
kd0 = [1.1; 0.9; 1.05];
[fd0, Ab, Fkd, vr0] = e3x_drag(v0, Rd, w3, emJ.dm, kd0, emJ.jac_floor);
assert(norm(vr0 - (v0 - w3)) <= 1e-15);
ep = 1e-6;
dA = zeros(3);
dK = zeros(3);
for j = 1:3
    e = zeros(3, 1);
    e(j) = ep;
    fp = e3x_drag(v0 + Rd*e, Rd, w3, emJ.dm, kd0, emJ.jac_floor);   % v_b + e
    fm = e3x_drag(v0 - Rd*e, Rd, w3, emJ.dm, kd0, emJ.jac_floor);
    dA(:, j) = (fp - fm)/(2*ep);
    fp = e3x_drag(v0, Rd, w3, emJ.dm, kd0 + e, emJ.jac_floor);
    fm = e3x_drag(v0, Rd, w3, emJ.dm, kd0 - e, emJ.jac_floor);
    dK(:, j) = (fp - fm)/(2*ep);
end
fprintf('test_e3x J: drag Ab error %.2e, Fkd error %.2e\n', max(abs(dA(:) - Ab(:))), max(abs(dK(:) - Fkd(:))));
assert(max(abs(dA(:) - Ab(:))) <= 1e-6 && max(abs(dK(:) - Fkd(:))) <= 1e-6);
% below the floor: Ab = -D1 diag(kd), fd = -(d0 + D1k vb)
vsm = w3 + Rd*[1e-12; -1e-12; 1e-12];
[fds, Abs] = e3x_drag(vsm, Rd, w3, emJ.dm, kd0, emJ.jac_floor);
D1k = emJ.dm.D1*diag(kd0);
assert(norm(Abs + D1k, 'fro') <= 1e-15);
assert(norm(fds + emJ.dm.d0 + D1k*(Rd.'*(vsm - w3))) <= 1e-15);

%% e3x_init equals e3_init when D1 = 0, d0 = 0 (ticket: "as e3_init with the mixed drag inverse")
assert(max(abs(x0(1:39) - x3)) <= 1e-10 && x0(40) == 0);
assert(max(max(abs(P0(1:38, 1:38) - P3))) <= 1e-10 && all(P0(39, :) == 0) && all(P0(:, 39) == 0));
% with D1 and d0 the init stays finite and consistent: the drag of the initial wind reproduces the accelerometer
emD = em0;
emD.dm = emJ.dm;
x1 = e3x_init(acc0, head0, zb0, zg0, emD);
assert(all(isfinite(x1)) && abs(norm(x1(ix.nq)) - 1) <= 1e-12 && x1(ix.nwz) == 0);

%% E: every extension off equals E3_EKF_STEP (2000 steps = 10 s at 200 Hz, run in the preamble)
assert(emE.dm.D1(1) == 0 && all(emE.dm.d0 == 0) && P0(39, 39) == 0);
dxE = max(abs(xb(1:39) - xa));
dPE = max(max(abs(Pb(1:38, 1:38) - Pa)));
fprintf('test_e3x E: max |dx| %.2e, max |dP| %.2e, x(40) = %g, max|P(39,:)| %.2e\n', dxE, dPE, xb(40), max(abs(Pb(39, :))));
assert(dxE <= 1e-10 && dPE <= 1e-10);
assert(xb(40) == 0 && all(Pb(39, :) == 0) && all(Pb(:, 39) == 0));

%% I: kd_meas 'inflate' (state taken from the end of E, run in the preamble)
emI = emE;
emI.R_acc = [0.04; 0.09];                       % TEST ONLY: per-axis R_acc, distinct
emI.kd_meas = 'inflate';
[~, ~, infoI] = e3x_step(xb, Pb, gyro, acc, head0, [], [], emI);
emS = emI;
emS.kd_meas = 'schmidt';
[~, ~, infoS] = e3x_step(xb, Pb, gyro, acc, head0, [], [], emS);
[~, Hraw] = e3x_meas(infoI.x_pred, emI);
Hk = Hraw(1:2, ix.kd);
assert(max(abs(Hk(:))) > 1e-6);                  % the kd columns are non-zero before inflation
Rexp = diag([emI.R_acc; emI.R_head]);
Rexp(1:2, 1:2) = Rexp(1:2, 1:2) + Hk*infoI.P_pred(ix.kd, ix.kd)*Hk.';
fprintf('test_e3x I: |R_used - (Rm + Hk Pkd Hk'')| %.2e, max|H(kd)| %.2e\n', max(max(abs(infoI.Rm - Rexp))), max(max(abs(infoI.H(:, ix.kd)))));
assert(max(max(abs(infoI.Rm - Rexp))) <= 1e-12);
assert(max(max(abs(infoI.H(:, ix.kd)))) <= 1e-12);
assert(max(max(abs(infoI.Racc_used - Rexp(1:2, 1:2)))) <= 1e-12);
keep = setdiff(1:ix.n, ix.kd);
assert(max(max(abs(infoI.H(:, keep) - Hraw(:, keep)))) <= 1e-12);
% 'schmidt': plain per-axis R, kd columns kept
assert(max(max(abs(infoS.Rm - diag([emS.R_acc; emS.R_head])))) <= 1e-15);
assert(max(max(abs(infoS.H(1:2, ix.kd) - Hk))) <= 1e-12);
assert(infoS.Racc_used(1, 1) == 0.04 && infoS.Racc_used(2, 2) == 0.09);
bad = 0;
try
    emX = emI;
    emX.kd_meas = 'nonsense';
    e3x_step(xb, Pb, gyro, acc, head0, [], [], emX);
catch
    bad = 1;
end
assert(bad == 1);

%% Q: Q blocks follow em fields set between two steps (formulas of e3_ekf_step.m:24-35)
emQ = emE;
emQ.q_wz = 0.01;                                % TEST ONLY
[x1, P1, info1] = e3x_step(xb, Pb, gyro, acc, head0, [], [], emQ);
em2 = emQ;
em2.sig_h = 1.7*emQ.sig_h;                      % TEST ONLY: new values
em2.tau_h = 0.6*emQ.tau_h;
em2.q_wbar = 3*emQ.q_wbar + 0.001;
em2.sig_v = 0.5*emQ.sig_v;
em2.tau_v = 2*emQ.tau_v;
em2.q_wz = 0.03;
[~, ~, info2] = e3x_step(x1, P1, gyro, acc, head0, [], [], em2);
for kk = 1:2
    if kk == 1
        e = emQ; xs = xb; Qs = info1.Q;
    else
        e = em2; xs = x1; Qs = info2.Q;
    end
    Rq = quat2rot_hamilton(xs(ix.nq));
    dt = e.dt;
    tw = [e.tau_h; e.tau_h; e.tau_v];
    ag = exp(-dt./tw);
    sw = [e.sig_h; e.sig_h; e.sig_v];
    ab = exp(-dt/e.beta_tau);
    qd = zeros(ix.n, 1);
    qd(ix.v) = e.q_v^2*dt;
    qd(ix.th) = e.gyro_nd^2*dt;
    qd(ix.ba) = e.q_ba^2*dt;
    qd(ix.bg) = e.q_bg^2*dt;
    qd(ix.wbar) = e.q_wbar^2*dt;
    qd(ix.wg) = sw.^2.*(1 - ag.^2);
    qd(ix.beta) = e.beta_sig.^2*(1 - ab^2);
    qd(ix.wz) = e.q_wz^2*dt;
    Qx = diag(qd);
    Qx(ix.v, ix.v) = Qx(ix.v, ix.v) + e.acc_nd^2*dt*(Rq(:, 3)*Rq(:, 3).');
    assert(max(max(abs(Qs - Qx))) <= 1e-16);
end
assert(abs(info2.Q(ix.wz, ix.wz) - em2.q_wz^2*em2.dt) <= 1e-18 && info1.Q(ix.wz, ix.wz) ~= info2.Q(ix.wz, ix.wz));
assert(info1.Q(ix.wbar(1), ix.wbar(1)) ~= info2.Q(ix.wbar(1), ix.wbar(1)));
fprintf('test_e3x Q: ok\n');

%% D2: em.D2 and em.dm.D2 must not diverge (error id e3x_dyn:D2, raised by E3X_DYN, hence by E3X_STEP)
emD2 = em0;
emD2.D2 = 1.1*em0.D2;                          % TEST ONLY: only em.D2 changed
id = '';
try
    e3x_step(xb, Pb, gyro, acc, head0, [], [], emD2);
catch err
    id = err.identifier;
end
assert(strcmp(id, 'e3x_dyn:D2'));
id = '';
try
    e3x_dyn(xb, gyro, acc, emD2);
catch err
    id = err.identifier;
end
assert(strcmp(id, 'e3x_dyn:D2'));
fprintf('test_e3x D2: ok\n');
disp('test_e3x: pass');
