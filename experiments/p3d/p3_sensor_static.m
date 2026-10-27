function out = p3_sensor_static(p, p3, pl, seed, T)
%P3_SENSOR_STATIC Sensor streams of one run with the truth held at the still-air trim.
%   out = P3_SENSOR_STATIC(p, p3, pl, seed, T): platform pl (P3_PARAMS) at its trim
%   (level, zero rates, specific force -g e3), sensors of P3_DRAW_RUN(seed, T):
%   gyro, acc (3 x n) at the IMU rate, the G1 gyro Gauss-Markov bias bgm (3 x n),
%   the magnetometer mag and its unquantized value mag0 (3 x nm, uT) at its rate,
%   baro height (1 x nb, m), GNSS fixes gnss (3 x ng, NaN at and after t_loss), the
%   GNSS error beta (3 x ng), fix times tg, draws D (noise removed), w_trim.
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
out.bgm = zeros(3, n);
for k = 1:n
    [out.gyro(:, k), out.acc(:, k)] = p3_imu(zeros(3, 1), f, k*dt, bgm, D, k, p, p3);
    out.bgm(:, k) = bgm;
    bgm = a_gm*bgm + s_gm*D.Ngm(:, k);
end
[~, ~, ci] = p3_rotor(w, pl);
c = mean(ci);
nm = round(T*p3.mag.rate);
[m, m0] = p3_mag(R, c, D, p3);
out.mag = repmat(m, 1, nm);
out.mag0 = repmat(m0, 1, nm);
out.c = c;
rg = p3.baro.rho*p.g;
out.baro = -xt(3) - (D.b_baro + p3.baro.noise_pa*D.Nbaro)/rg;
ng = size(D.Nbeta, 2);
tg = (1:ng)/p3.gnss.rate;
sg = p3.gnss.sigma_h*[1; 1; p3.gnss.vert];
sw = p3.gnss.white*[1; 1; p3.gnss.vert];
[a_b, s_b] = gauss_markov_coeffs(1/p3.gnss.rate, p3.gnss.tau, 1);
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
out.D = rmfield(D, {'Ngyro', 'Nacc', 'Ngm', 'Nbaro', 'Nbeta', 'Ngw', 'Ngust'});
out.w_trim = w;
end
