% TEST_E3 Stage B3b check J: E0-3D Jacobians (E3_DYN F rows v / th, E3_MEAS H) vs central
% differences of the continuous functions at 20 random states; max relative error <= 1e-4.
% Also the PCRB-3D model: A3_TRIM equilibrium and A3_MODEL size.
root = add_project_paths();
for d = {'wpr', 'wpn', 'p3d'}
    addpath(fullfile(root, 'experiments', d{1}));
end
p = params_default();
c = sk8_px4_params(p);
pw = wpn_sk8px4(p, wpr_params(p), c, 'WORST');
p3 = p3_sk8px4(p3_params(pw), c);
em = e3_model(pw, c, p3, [0.3; -0.5; 0.8], [0.2; -0.1], [6; 3; 0], 1.5);
ix = em.ix;
rs = rand_stream(1);
emax = 0;
for trial = 1:20
    u = stream_randn(rs, 39, 1);
    x = zeros(39, 1);
    x(1:3) = 10*u(1:3);
    x(4:6) = [5; 0; 0] + u(4:6);
    q = [1; 0.15*u(7:9)];
    x(7:10) = q/norm(q);
    r = 0.02*u(11:39);
    r(7:8) = [-6; -3] + u(17:18);
    r(9:11) = 0.5*u(19:21);
    r(19:21) = 1 + 0.1*u(29:31);
    x(11:39) = r;
    gyro = 0.3*stream_randn(rs, 3, 1);
    acc = [0.5; -0.3; -9.9] + 0.1*stream_randn(rs, 3, 1);
    [F, a0, om0] = e3_dyn(x, gyro, acc, em);
    [h0, H] = e3_meas(x, em);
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
            if sg > 0
                xp = xi;
            else
                xm = xi;
            end
        end
        [~, ap, omp] = e3_dyn(xp, gyro, acc, em);
        [~, am, omm] = e3_dyn(xm, gyro, acc, em);
        Rh = quat2rot_hamilton(x(7:10));
        dv = (ap - am)/(2*ep);
        dth = Rh*(omp - omm)/(2*ep);          % attitude error rate: R_hat d(om)
        hp = e3_meas(xp, em);
        hm = e3_meas(xm, em);
        dh = (hp - hm)/(2*ep);
        dh(3) = mod(hp(3) - hm(3) + pi, 2*pi) - pi;
        dh(3) = dh(3)/(2*ep);
        an = [F(ix.v, j); F(ix.th, j); H(:, j)];
        nm = [dv; dth; dh];
        sc = max(1, max(abs(an)));
        emax = max(emax, max(abs(an - nm))/sc);
    end
end
fprintf('test_e3: max relative Jacobian error %.2e\n', emax);
assert(emax <= 1e-4);
% A3 trim: equilibrium of the mixed law in a wind
D2 = p3.plat(1).D2;
[R0, T0, fb0] = a3_trim(diag([2.9 2.1 2.6]), 0.2*D2, em.m, p.g, [5; 0; 0] - [-6; 3; 0], 0);
res = [0; 0; p.g] + R0*fb0;
assert(norm(res) < 1e-9 && T0 > em.m*p.g);
mp = p3_mission_params(pw, p3);
P = a3_params(pw, p3, mp, [-6; 3; 0], 1.5, diag([2.9 2.1 2.6]), 0.2*D2);
M = a3_model(P, true);
assert(M.n == 35 && all(isfinite(M.Phi(:))) && max(abs(eig(M.Phi))) <= 1 + 1e-9);
disp('test_e3: pass');

