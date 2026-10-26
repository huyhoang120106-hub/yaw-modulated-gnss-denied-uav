function out = p3_sensor_static(p, p3, pl, seed, T)
%P3_SENSOR_STATIC Sensor streams of one run with the truth held at the still-air trim.
%   out = P3_SENSOR_STATIC(p, p3, pl, seed, T): platform pl (P3_PARAMS) at its trim
%   (level, zero rates, specific force -g e3), sensors of P3_DRAW_RUN(seed, T):
%   gyro, acc, mag (3 x n), motor speeds (4 x n) at the IMU rate, the G1 gyro
%   Gauss-Markov bias bgm (3 x n), baro (1 x nb), GNSS fixes gnss (3 x ng, NaN
%   at and after t_loss), the GNSS error beta (3 x ng) and fix times tg; draws D.
D = p3_draw_run(p, p3, seed, T);
[xt, w] = p3_trim(pl, p.g);
R = quat2rot_hamilton(xt(7:10));
f = [0; 0; -p.g];
dt = 1/p.imu.rate;
n = round(T*p.imu.rate);
[a_gm, s_gm] = gauss_markov_coeffs(dt, p3.imu.bg_gm_tau, p3.imu.bg_gm_sigma);
bgm = D.bgm0;
out.gyro = zeros(3, n);
out.acc = zeros(3, n);
out.mag = zeros(3, n);
out.mot = zeros(4, n);
out.bgm = zeros(3, n);
for k = 1:n
    [out.gyro(:, k), out.acc(:, k)] = p3_imu(zeros(3, 1), f, k*dt, bgm, D, k, p, p3);
    out.bgm(:, k) = bgm;
    bgm = a_gm*bgm + s_gm*D.Ngm(:, k);
    out.mag(:, k) = p3_mag(R, w, w, D, k, p, p3);
    out.mot(:, k) = w + p3.motor.noise_rel*mean(w)*D.Nmot(:, k);
end
out.baro = -xt(3) + p3.baro.noise*D.Nbaro;
ng = size(D.Nbeta, 2);
tg = (1:ng)/p.gnss.rate;
sg = p.gnss.sigma_h*[1; 1; p3.gnss.vert_factor];
sw = p.gnss.sigma_white*[1; 1; p3.gnss.vert_factor];
[a_b, s_b] = gauss_markov_coeffs(1/p.gnss.rate, p.gnss.gm_tau, 1);
beta = D.beta0;
out.beta = zeros(3, ng);
out.gnss = NaN(3, ng);
for j = 1:ng
    beta = a_b*beta + s_b*sg.*D.Nbeta(:, j);
    out.beta(:, j) = beta;
    if tg(j) < D.t_loss
        out.gnss(:, j) = xt(1:3) + beta + sw.*D.Ngw(:, j);
    end
end
out.tg = tg;
out.D = rmfield(D, {'Ngyro', 'Nacc', 'Ngm', 'Nmag', 'Nmot', 'Nbaro', 'Nbeta', 'Ngw', 'Ngust'});
out.w_trim = w;
end
