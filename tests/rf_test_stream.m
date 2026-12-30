function D = rf_test_stream(T)
%RF_TEST_STREAM T seconds of a synthetic log in the form of RF_CONVERT.PY, for TEST_P3N_RF: constant wind, linear drag, a tilted, turning drone on a varying path. All numbers TEST ONLY.
dt = 0.005;
n = round(T/dt);
t = (0:n)*dt;
g = 9.81;
D.k = [0.30; 0.25];
D.off = [0.12; -0.08];
D.ba = [0.05; -0.04; 0.02];
w = [2; -1; 0];
v = [6*sin(0.35*t); 5*sin(0.5*t + 0.4); 0.2*sin(0.2*t)];
a = [2.1*cos(0.35*t); 2.5*cos(0.5*t + 0.4); 0.04*cos(0.2*t)];
p = [6/0.35*(1 - cos(0.35*t)); 10*(cos(0.4) - cos(0.5*t + 0.4)); (1 - cos(0.2*t))];
psi = 0.1*t + 0.3;
B = [18; 3; 42];
R = zeros(3, 3, n + 1);
f = zeros(3, n + 1);
for i = 1:n + 1
    % attitude: thrust along -z body carries weight, acceleration and drag (fixed point of the body drag)
    Ri = eye(3);
    c = cos(psi(i));
    s = sin(psi(i));
    fb = [0; 0; -g];
    for q = 1:6
        z = [0; 0; g] - a(:, i) + Ri*[fb(1:2); 0];
        z = z/norm(z);
        x = [c; s; 0] - z*(z.'*[c; s; 0]);
        y = cross(z, x/norm(x));
        x = cross(y, z);
        Ri = [x, y, z];
        vb = Ri.'*(v(:, i) - w);
        fb(1:2) = -D.k.*vb(1:2) + D.off;
    end
    R(:, :, i) = Ri;
    f(:, i) = Ri.'*(a(:, i) - [0; 0; g]);
end
D.dt = dt;
D.n = n;
D.gyro = zeros(3, n);
D.acc = zeros(3, n);
for i = 1:n
    W = R(:, :, i).'*R(:, :, i + 1);
    D.gyro(:, i) = [W(3, 2) - W(2, 3); W(1, 3) - W(3, 1); W(2, 1) - W(1, 2)]/2/dt;
    D.acc(:, i) = (f(:, i) + f(:, i + 1))/2 + D.ba;
end
D.kg = 0:40:n;
j = D.kg + 1;
D.zg = p(:, j);
D.zv = v(:, j);
D.t_last = D.kg*dt;
D.kb = 0:40:n;
D.zb = -p(3, j);
D.km = 0:100:n;
D.zm = zeros(3, numel(D.km));
for i = 1:numel(D.km)
    D.zm(:, i) = R(:, :, D.km(i) + 1).'*B;
end
D.q = zeros(4, numel(j));
for i = 1:numel(j)
    Ri = R(:, :, j(i));
    q0 = sqrt(1 + trace(Ri))/2;
    D.q(:, i) = [q0; (Ri(3, 2) - Ri(2, 3))/4/q0; (Ri(1, 3) - Ri(3, 1))/4/q0; (Ri(2, 1) - Ri(1, 2))/4/q0];
end
D.Rk = reshape(R(:, :, j(2:end)), 9, []);
D.psi = zeros(1, n);
for i = 1:n
    D.psi(i) = atan2(R(2, 1, i + 1), R(1, 1, i + 1));
end
D.cut = T - 5;
D.g = g;
D.B = B;
D.acc_id = 3670026;
D.delay = 0;
end
