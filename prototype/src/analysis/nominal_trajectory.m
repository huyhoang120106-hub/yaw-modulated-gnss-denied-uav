function nom = nominal_trajectory(P, policy, T_end, dt)
%NOMINAL_TRAJECTORY Noise-free, perfectly tracked flight with a yaw policy.
%   nom = NOMINAL_TRAJECTORY(P, policy, T_end, dt) samples the reference at
%   step dt and recovers the attitude by differential flatness, including the
%   rotor drag in the mean wind (fixed-point iteration on the thrust axis).
%   Returns nom.t, and per step the struct array nom.x (p, v, R, bg, ba, w)
%   together with the IMU readings nom.omega_m and nom.acc_m (true biases,
%   no noise).

N = round(T_end/dt) + 1;
g = P.g;
D = P.quad.drag;
wind = P.wind.mean_speed*[cos(P.wind.mean_dir); sin(P.wind.mean_dir); 0];

t = (0:N-1)*dt;
Rs = zeros(3, 3, N);
ps = zeros(3, N);
vs = zeros(3, N);
as = zeros(3, N);
for k = 1:N
    ref = lemniscate_reference(t(k), P.traj);
    psi = yaw_reference(t(k), ref, policy);
    R = euler_to_rot(0, 0, psi);
    for it = 1:4
        f = ref.a + [0; 0; g] + R*(D*(R'*(ref.v - wind)));
        R = attitude_from_thrust(f, psi);
    end
    Rs(:, :, k) = R;
    ps(:, k) = ref.p;
    vs(:, k) = ref.v;
    as(:, k) = ref.a;
end

nom.t = t;
nom.dt = dt;
nom.x = struct('p', {}, 'v', {}, 'R', {}, 'bg', {}, 'ba', {}, 'w', {});
nom.omega_m = zeros(3, N);
nom.acc_m = zeros(3, N);
for k = 1:N
    R = Rs(:, :, k);
    if k < N
        om = logm_so3(R'*Rs(:, :, k+1))/dt;
    else
        om = nom.omega_m(:, k-1) - P.imu.gyro_bias;
    end
    nom.x(k).p = ps(:, k);
    nom.x(k).v = vs(:, k);
    nom.x(k).R = R;
    nom.x(k).bg = P.imu.gyro_bias;
    nom.x(k).ba = P.imu.acc_bias;
    nom.x(k).w = wind(1:2);
    nom.omega_m(:, k) = om + P.imu.gyro_bias;
    nom.acc_m(:, k) = R'*(as(:, k) + [0; 0; g]) + P.imu.acc_bias;
end
end

function R = attitude_from_thrust(f, psi)
b3 = f/norm(f);
b2 = cross(b3, [cos(psi); sin(psi); 0]);
b2 = b2/norm(b2);
R = [cross(b2, b3), b2, b3];
end
