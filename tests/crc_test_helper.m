function out = crc_test_helper(what, varargin)
%CRC_TEST_HELPER Helpers of TEST_P3N_CRC (the rival Crocoll on the strapdown base): script tests have no local functions, so they are here.
%   Y = CRC_TEST_HELPER('fly', em, dm, w, T, ge, seed): sensor samples of a point mass tilting in roll and pitch at a held height for T s, with the TRUE drag law dm (d0, D1, D2)
%       and the constant wind w (3 x 1): Y.gyro, acc (3 x n), head (1 x n), zg, zv (3 x n, NaN between the fixes, one every ge steps), v, q (truth at the sample). TEST ONLY values.
%   s = CRC_TEST_HELPER('sens', Y, k, dt, loss): the sample k as P3N_SENSORS gives it; no fix from the time loss [s] on
switch what
    case 'fly'
        [em, dm, w, T, ge, seed] = varargin{:};
        dt = em.dt;
        n = round(T/dt);
        rs = rand_stream(seed);
        Y = struct('gyro', zeros(3, n), 'acc', zeros(3, n), 'head', zeros(1, n), 'zg', NaN(3, n), 'zv', NaN(3, n), 'v', zeros(3, n), 'q', zeros(4, n));
        p = zeros(3, 1);
        v = zeros(3, 1);
        att = @(t) [0.30*sin(2*pi*t/9); 0.30*sin(2*pi*t/13); 0.4*sin(2*pi*t/40)];       % TEST ONLY: roll, pitch, yaw [rad]
        for k = 1:n
            R0 = rot(att((k - 1)*dt));
            R1 = rot(att(k*dt));
            W = R0.'*R1;
            om = [W(3, 2) - W(2, 3); W(1, 3) - W(3, 1); W(2, 1) - W(1, 2)]/(2*dt);      % body rate over the step
            fd = e3x_drag(v, R0, w, dm, ones(3, 1), em.jac_floor)/em.m;
            fz = (-em.g - R0(3, 1:2)*fd(1:2))/R0(3, 3);         % the thrust that holds the height
            f = [fd(1:2); fz];
            Y.gyro(:, k) = om + 1e-3*stream_randn(rs, 3, 1);
            Y.acc(:, k) = f + 0.05*stream_randn(rs, 3, 1);
            a = [0; 0; em.g] + R0*f;
            p = p + v*dt + 0.5*a*dt^2;
            v = v + a*dt;
            Y.v(:, k) = v;
            Y.head(k) = atan2(R1(2, 1), R1(1, 1)) + 0.01*stream_randn(rs, 1, 1);
            if mod(k, ge) == 0
                Y.zg(:, k) = p + 0.5*stream_randn(rs, 3, 1);
                Y.zv(:, k) = v + 0.05*stream_randn(rs, 3, 1);
            end
        end
        out = Y;
    case 'sens'
        [Y, k, dt, loss] = varargin{:};
        zg = [];
        zv = [];
        if isfinite(Y.zg(1, k)) && k*dt < loss
            zg = Y.zg(:, k);
            zv = Y.zv(:, k);
        end
        out = struct('t', k*dt, 'k', k, 'gyro', Y.gyro(:, k), 'acc', Y.acc(:, k), 'head', Y.head(k), 'zb', [], 'zg', zg, 'zv', zv, 'zm', []);
    otherwise
        error('crc_test_helper:what', 'unknown helper %s', what);
end
end

function R = rot(e)
c = cos(e);
s = sin(e);
Rx = [1 0 0; 0 c(1) -s(1); 0 s(1) c(1)];
Ry = [c(2) 0 s(2); 0 1 0; -s(2) 0 c(2)];
Rz = [c(3) -s(3) 0; s(3) c(3) 0; 0 0 1];
R = Rz*Ry*Rx;
end
