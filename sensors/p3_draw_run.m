function D = p3_draw_run(p, p3, seed, T)
%P3_DRAW_RUN Random draws of one Phase 3D run (CLAUDE.md rule 4), fixed order.
%   D = P3_DRAW_RUN(p, p3, seed, T), p3 = P3_PARAMS(p): one RAND_STREAM(seed), then
%     u_imu (30)   IMU errors (IMU_DRAW_ERRORS; gyro thermal x p3.imu.gyro_thermal)
%     u_si (6)     soft iron: S symmetric, entries x p3.mag.soft
%     u_hi (3)     hard iron x p3.mag.hard_true [uT]
%     z_mc (3)     motor-interference direction; |k_mc| = p3.mag.mc_frac(p3.mag.mc_case) |B|
%     u_baro (1)   barometer bias x p3.baro.bias_pa [Pa]
%     z_gm (3)     initial G1 gyro Gauss-Markov bias
%     z_gnss (3)   initial GNSS Gauss-Markov error
%     u_loss (1)   t_loss = p3.loss.range(1) + diff(p3.loss.range) u_loss
%   then the noise of a flight of T s (T = [] -> t_loss + p3.loss.outage): at the
%   IMU rate Ngyro, Nacc, Ngm (3 each); Nbaro at the barometer rate; Nbeta, Ngw
%   (3 each) at the GNSS rate; Ngust (5) at the truth rate. The magnetometer has
%   no random noise (IST8310: quantization only).
rs = rand_stream(seed);
u_imu = 2*stream_rand(rs, 30, 1) - 1;
u_si = 2*stream_rand(rs, 6, 1) - 1;
u_hi = 2*stream_rand(rs, 3, 1) - 1;
z_mc = stream_randn(rs, 3, 1);
u_baro = 2*stream_rand(rs, 1, 1) - 1;
z_gm = stream_randn(rs, 3, 1);
z_gnss = stream_randn(rs, 3, 1);
u_loss = stream_rand(rs, 1, 1);
D.seed = seed;
D.ie = imu_draw_errors(p.imu, u_imu);
D.ie.cg = p3.imu.gyro_thermal*D.ie.cg;
b = p3.mag.soft*u_si;
D.S_si = [b(1), b(4), b(5); b(4), b(2), b(6); b(5), b(6), b(3)];
D.b_hi = p3.mag.hard_true*u_hi;
D.k_mc = p3.mag.mc_frac(p3.mag.mc_case)*p3.mag.B*z_mc/norm(z_mc);
D.b_baro = p3.baro.bias_pa*u_baro;
D.bgm0 = p3.imu.bg_gm_sigma*z_gm;
if isfield(p3.imu, 'bg_gm_zero_start') && p3.imu.bg_gm_zero_start
    D.bgm0 = zeros(3, 1);               % stage B3 (P3_SK8PX4): drift from take-off
end
D.beta0 = p3.gnss.sigma_h*[1; 1; p3.gnss.vert].*z_gnss;
D.t_loss = p3.loss.range(1) + diff(p3.loss.range)*u_loss;
if nargin < 4 || isempty(T)
    T = D.t_loss + p3.loss.outage;
end
D.T = T;
n = round(T*p.imu.rate);
D.Ngyro = stream_randn(rs, 3, n);
D.Nacc = stream_randn(rs, 3, n);
D.Ngm = stream_randn(rs, 3, n);
D.Nbaro = stream_randn(rs, 1, floor(T*p3.baro.rate));
ng = floor(T*p3.gnss.rate);
D.Nbeta = stream_randn(rs, 3, ng);
D.Ngw = stream_randn(rs, 3, ng);
D.Ngust = stream_randn(rs, 5, round(T/p.sim.dt_truth));
end
