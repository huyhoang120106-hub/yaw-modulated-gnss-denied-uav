function out = akf5_test_helper(what, varargin)
%AKF5_TEST_HELPER Helpers of TEST_AKF5 (IAE / VB on the strapdown base): script tests have no local functions, so they are here.
%   A = AKF5_TEST_HELPER('A', mode, em, N): the adaptive block of mode 'iaer' / 'vb' with every window N epochs (TEST ONLY); N = Inf: no adaptation yet
%       (iaer: a window longer than any test run; vb: a prior of near-infinite weight, as TEST_AKF3 K)
%   ok = AKF5_TEST_HELPER('detect', em, seed): 1 x 5 logical, true = fine:
%       [K equal to E5X_STEP before adaptation, all groups; follow the accelerometer; gyro / wind rows of Q; R applied once the windows are full; info]
switch what
    case 'A'
        [mode, em, N] = varargin{:};
        s = akf3_settings(mode, akf_params(), em);
        if isinf(N)
            N = 2000;                       % TEST ONLY: longer than any loop below
            s.alpha0 = 1e12;                % TEST ONLY: VB keeps its default R
        end
        s.N_am = N;
        s.N_b = N;
        s.N_g = N;
        out = akf3_init(s, diag([em.R_acc(:); em.R_head]), em.R_baro, em.R_gnss, em.ix.n);
    case 'detect'
        [em, seed] = varargin{:};
        ix = em.ix;
        dt = em.dt;
        g = em.g;
        ok = true(1, 5);
        rs = rand_stream(seed);
        dmax = @(a, b) max(abs(a(:) - b(:)));
        x0 = e5x_test_helper('state', ix, rs, em);
        gyro = 0.3*stream_randn(rs, 3, 1);
        acc = [0.5; -0.3; -9.9] + 0.1*stream_randn(rs, 3, 1);
        zb = -x0(3) + 0.4;
        zg = x0(ix.np) + [0.4; -0.3; 0.2];
        zv = x0(ix.nv) + [0.2; 0.1; -0.1];
        zz = {[], [], []; zb, [], []; [], zg, []; [], [], zv; zb, zg, zv};
        md = {'iaer', 'vb'};
        for m = 1:2
            A = akf5_test_helper('A', md{m}, em, Inf);
            for i = 1:size(zz, 1)
                [xa, Pa] = akf5_step(x0, em.P0, gyro, acc, 0.35, zz{i, 1}, zz{i, 2}, zz{i, 3}, em, A);
                [xe, Pe] = e5x_step(x0, em.P0, gyro, acc, 0.35, zz{i, 1}, zz{i, 2}, zz{i, 3}, em);
                ok(1) = ok(1) && dmax(xa, xe) <= 1e-8 && dmax(Pa, Pe) <= 1e-8;
            end
        end
        % the velocity follows the accelerometer (drag measurement off): v_x = 0.5 t
        emf = em;
        emf.R_acc = [1e12; 1e12];
        A = akf5_test_helper('A', 'iaer', emf, Inf);
        [x, P] = e3x_init([0; 0; -g], 0, 0, [0; 0; 0], emf);
        for k = 1:400
            [x, P, A] = akf5_step(x, P, [0; 0; 0], [0.5; 0; -g], 0, [], [], [], emf, A);
        end
        ok(2) = abs(x(ix.nv(1)) - 0.5*400*dt) < 5e-3 && max(abs(x(ix.nv(2:3)))) < 5e-3;
        % the process noise is E5X_STEP's
        A = akf5_test_helper('A', 'iaer', em, Inf);
        [~, ~, ~, ia] = akf5_step(x0, em.P0, gyro, acc, 0.35, [], [], [], em, A);
        [~, ~, ie] = e5x_step(x0, em.P0, gyro, acc, 0.35, [], [], [], em);
        ok(3) = isequal(ia.Q, ie.Q);
        % IAE-R with full windows: the step equals E5X_STEP carrying the windows' R of each group (the GNSS velocity keeps em.R_vel)
        A = akf5_test_helper('A', 'iaer', em, 5);
        x = x0;
        P = em.P0;
        for k = 1:12
            [x, P, A] = akf5_step(x, P, gyro, acc + 0.3*stream_randn(rs, 3, 1), 0.35 + 0.05*stream_randn(rs, 1, 1), zb + 0.5*stream_randn(rs, 1, 1), ...
                zg + stream_randn(rs, 3, 1), zv + 0.2*stream_randn(rs, 3, 1), em, A);
        end
        sn = akf3_snap(A);
        er = em;
        er.R_acc = sn.R_am(1:2);
        er.R_head = sn.R_am(3);
        er.R_baro = sn.R_b;
        er.R_gnss = diag(sn.R_g(:));
        [xa, Pa, ~, inf4] = akf5_step(x, P, gyro, acc, 0.35, zb, zg, zv, em, A);
        [xe, Pe] = e5x_step(x, P, gyro, acc, 0.35, zb, zg, zv, er);
        [xn, ~] = e5x_step(x, P, gyro, acc, 0.35, zb, zg, zv, em);
        ok(4) = dmax(xa, xe) <= 1e-8 && dmax(Pa, Pe) <= 1e-8 && dmax(xa, xn) > 1e-6;    % and it is not the fixed-R step
        ok(5) = isfield(inf4, 'R_am') && isfield(inf4, 'R_b') && isfield(inf4, 'R_g') && numel(inf4.nu) == 10;
        out = ok;
    otherwise
        error('akf5_test_helper:what', 'unknown helper %s', what);
end
end
