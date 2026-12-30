function out = e5x_test_helper(what, varargin)
%E5X_TEST_HELPER Helpers of TEST_E5X (E2 v5 strapdown base): script tests have no local functions, so they are here.
%   x = E5X_TEST_HELPER('state', ix, rs, em): a random 40 x 1 nominal state (TEST ONLY values; rs from RAND_STREAM)
%   emax = E5X_TEST_HELPER('jac', em, ntrial, seed): max relative error of E5X_DYN's F (rows p, v, th) against central differences
%   ok = E5X_TEST_HELPER('detect', em, g): the behaviour detector of the v5 step: 1 x 5 logical [jac hover follow Qiso bias], true = fine
%   F = E5X_TEST_HELPER('refstep', F, sens): the e3x / akf3 branch of P3N_FLYER_STEP at HEAD before E2 v5 (commit 404f2df), written out with the frozen steps
%   d = E5X_TEST_HELPER('mutate', file, old, new, tag): a temp dir holding a copy of estimator/<file> with the text OLD replaced by NEW (error if OLD is absent or not unique)
switch what
    case 'state'
        [ix, rs, em] = varargin{:};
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
        r(22:25) = 0.05*u(32:35);                  % S_a nonzero: the (I - S_a) terms are exercised
        x(11:39) = r;
        x(ix.nwz) = 0.5*u(40);
        out = x;
    case 'jac'
        [em, ntrial, seed] = varargin{:};
        ix = em.ix;
        rs = rand_stream(seed);
        emax = 0;
        for trial = 1:ntrial
            x = e5x_test_helper('state', ix, rs, em);
            gyro = 0.3*stream_randn(rs, 3, 1);
            acc = [0.5; -0.3; -9.9] + 0.1*stream_randn(rs, 3, 1);
            [F, ~, ~] = e5x_dyn(x, gyro, acc, em);
            ep = 1e-6;
            for j = 1:ix.n
                xs = cell(1, 2);
                sg = [1 -1];
                for i = 1:2
                    d = zeros(ix.n, 1);
                    d(j) = sg(i)*ep;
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
                    xs{i} = xi;
                end
                [~, ap, omp] = e5x_dyn(xs{1}, gyro, acc, em);
                [~, am, omm] = e5x_dyn(xs{2}, gyro, acc, em);
                Rh = quat2rot_hamilton(x(7:10));
                dv = (ap - am)/(2*ep);
                dth = Rh*(omp - omm)/(2*ep);
                dp = x(ix.nv)*0;
                if any(j == ix.v)
                    dp(j - ix.v(1) + 1) = 1;       % the position rows: d p_dot / d v = I, zero elsewhere (the nominal p is not a function of the others)
                end
                an = [F(ix.p, j); F(ix.v, j); F(ix.th, j)];
                nm = [dp; dv; dth];
                sc = max(1, max(abs(an)));
                emax = max(emax, max(abs(an - nm))/sc);
            end
        end
        out = emax;
    case 'detect'
        [em, g] = varargin{:};
        ix = em.ix;
        dt = em.dt;
        ok = false(1, 5);
        ok(1) = e5x_test_helper('jac', em, 6, 92834) <= 1e-4;
        % hover, no wind, no truth: no drift in 600 steps with every measurement on
        em.q_wz = 0;
        [x, P] = e3x_init([0; 0; -g], 0, 0, [0; 0; 0], em);
        x0 = x;
        for k = 1:600
            zg = [];
            zv = [];
            if mod(k, em.gnss_every) == 0
                zg = [0; 0; 0];
                zv = [0; 0; 0];
            end
            [x, P] = e5x_step(x, P, [0; 0; 0], [0; 0; -g], 0, 0, zg, zv, em);
        end
        ok(2) = max(abs(x(ix.np) - x0(ix.np))) < 1e-6 && max(abs(x(ix.nv))) < 1e-6 && all(isfinite(P(:)));
        % the velocity follows the ACCELEROMETER: a constant 0.5 m/s^2 along x with the drag measurement switched off (huge R_acc), no GNSS: v_x = 0.5 t
        emf = em;
        emf.R_acc = [1e12; 1e12];
        emf.kd_meas = 'schmidt';
        [x, P] = e3x_init([0; 0; -g], 0, 0, [0; 0; 0], emf);
        nst = 400;
        for k = 1:nst
            [x, P] = e5x_step(x, P, [0; 0; 0], [0.5; 0; -g], 0, [], [], [], emf);
        end
        ok(3) = abs(x(ix.nv(1)) - 0.5*nst*dt) < 5e-3 && abs(x(ix.nv(2))) < 5e-3 && abs(x(ix.nv(3))) < 5e-3;
        % Q(v, v) is isotropic: (q_v^2 + acc_nd^2) dt I at any attitude (three accelerometer axes feed the strapdown velocity)
        rs = rand_stream(92835);
        xq = e5x_test_helper('state', ix, rs, em);
        [~, ~, iq] = e5x_step(xq, em.P0, [0; 0; 0], [0.2; -0.1; -g], 0.1, [], [], [], em);
        Qv = iq.Q(ix.v, ix.v);
        ok(4) = max(max(abs(Qv - (em.q_v^2 + em.acc_nd^2)*dt*eye(3)))) < 1e-15;
        % the accelerometer bias is subtracted: a bias estimate of +0.3 on x cancels a 0.3 reading (v stays 0), the wrong sign doubles it
        xb = zeros(40, 1);
        xb(ix.nq(1)) = 1;
        xb(ix.nrest(1)) = 0.3;                  % b_a x
        [~, ab] = e5x_dyn(xb, [0; 0; 0], [0.3; 0; -g], em);
        ok(5) = max(abs(ab)) < 1e-12;
        out = ok;
    case 'refstep'
        [F, sens] = varargin{:};
        if ~isempty(F.post)
            [F.post, F.em] = e3g_pre(F.post, sens.acc, F.em);
        end
        vel = isfield(F.em, 'vel_fuse') && F.em.vel_fuse;
        if strcmp(F.kind, 'akf3')
            if vel
                [F.x, F.P, F.A, F.info] = akf3_step_v2(F.x, F.P, sens.gyro, sens.acc, sens.head, sens.zb, sens.zg, sens.zv, F.em, F.A);
            else
                [F.x, F.P, F.A, F.info] = akf3_step(F.x, F.P, sens.gyro, sens.acc, sens.head, sens.zb, sens.zg, F.em, F.A);
            end
        else
            if vel
                [F.x, F.P, F.info] = e3x_step_v2(F.x, F.P, sens.gyro, sens.acc, sens.head, sens.zb, sens.zg, sens.zv, F.em);
            else
                [F.x, F.P, F.info] = e3x_step(F.x, F.P, sens.gyro, sens.acc, sens.head, sens.zb, sens.zg, F.em);
            end
        end
        [~, ~, F.om] = e3x_dyn(F.x, sens.gyro, sens.acc, F.em);
        if ~isempty(F.post)
            ge = F.em.gnss_every;
            if mod(sens.k, ge) == 0
                if isempty(sens.zg)
                    if isinf(F.kl)
                        F.kl = sens.k;
                    end
                else
                    F.kl = Inf;
                end
            end
            zv = NaN(3, 1);
            if ~isempty(sens.zv)
                zv = sens.zv(:);
            end
            [F.post, F.em] = e3g_post(F.post, F.x, sens.acc, zv, sens.k, F.kl, ge, F.em.dt, F.em);
            if F.post.cal_new
                F.post.cal_new = false;
                [F.x, F.P, F.em] = e3g_cal_apply(F.x, F.P, F.em, F.post.cal);
            end
        end
        F.k = F.k + 1;
        out = F;
    case 'mutate'
        [file, old, new, tag] = varargin{:};
        root = fileparts(fileparts(mfilename('fullpath')));
        txt = fileread(fullfile(root, 'estimator', file));
        k = strfind(txt, old);
        if numel(k) ~= 1
            error('e5x_test_helper:mutate', 'the text to mutate occurs %d times in %s (need exactly 1): %s', numel(k), file, old);
        end
        d = [tempname() '_e5x_mut_' tag];
        mkdir(d);
        fid = fopen(fullfile(d, file), 'w');
        fwrite(fid, [txt(1:k - 1) new txt(k + numel(old):end)]);
        fclose(fid);
        out = d;
    otherwise
        error('e5x_test_helper:what', 'unknown helper %s', what);
end
end
