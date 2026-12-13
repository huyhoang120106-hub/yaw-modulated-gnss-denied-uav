function [sens, Ss] = p3n_sensors(Ss, x, f, k, D, C)
%P3N_SENSORS Sensor block of one S5 3D flight (S5_design.md Section 3): the B3 block of P3_MISSION
%   (p3_mission.m:233-254: IMU with errors, heading, barometer, GNSS position) plus 3-axis real vibration
%   on the accelerometer, GNSS velocity (Doppler) at each fix, and the zone rule of wpn_simulate.m:1027.
%     [~, Ss] = P3N_SENSORS([], [], [], 0, D, C)     initialise the sensor state (sens = [])
%     [sens, Ss] = P3N_SENSORS(Ss, x, f, k, D, C)  sample k (1-based, after the truth step to time k dt)
%     [lib, sg] = P3N_SENSORS('vib_lib', root, n3) the vibration library: lib{v} 3 x n (ax, ay, az) and
%                                                  sg(v) the horizontal per-sample sigma (as env_run.m vib_lib)
%   x truth (17 x 1: p, v, q, omega, Om) and f the specific force of the last truth substep: truth enters
%   only here, in the sensors, never in the estimator. D = P3N_DRAW_RUN. C: p, p3, n3 (P3N_PARAMS),
%   mis_on (logical: the mission zone rule is active), vib ([] = no vibration, or struct lib, label:
%   'vrlo' | 'vrmid' | 'vrhi' | 'vrall', the group of the segment's table column vib).
%   sens: t, k, gyro (3), acc (3), head, zb ([] or 1), zg ([] or 3), zv ([] or 3, NED m/s).
%   Ss.s_e = the true x(1) at k_loss (zone edge); Ss.vib_iv, Ss.vib_off the replayed vehicle and offset.
if ischar(Ss)
    [sens, Ss] = vib_library(x, f);
    return;
end
p = C.p;
p3 = C.p3;
n3 = C.n3;
dt = 1/p.imu.rate;
if k == 0
    Ss = struct();
    Ss.a_gm = exp(-dt/p3.imu.bg_gm_tau);
    Ss.s_gm = p3.imu.bg_gm_sigma*sqrt(1 - Ss.a_gm^2);
    Ss.bgm = D.bgm0;
    Ss.b_bar = D.b_baro/(p3.baro.rho*p.g);
    Ss.s_bar = p3.baro.noise_pa/(p3.baro.rho*p.g);
    Ss.a_b = exp(-1/(p3.gnss.rate*p3.gnss.tau));
    Ss.s_b = p3.gnss.sigma_h*[1; 1; p3.gnss.vert]*sqrt(1 - Ss.a_b^2);
    Ss.beta = D.beta0;
    Ss.gw = p3.gnss.white*[1; 1; p3.gnss.vert];
    Ss.ib = 0;
    Ss.igs = 0;
    Ss.k_loss = round(D.t_loss/dt);
    Ss.gnss_every = round(p.imu.rate/p3.gnss.rate);
    Ss.baro_every = round(p.imu.rate/p3.baro.rate);
    Ss.s_e = NaN;
    Ss.s_gv = n3.gnss_vel.sigma_range(1) + D.u_gv*diff(n3.gnss_vel.sigma_range);
    Ss.vib_iv = 0;
    Ss.vib_off = 0;
    Ss.vib = [];
    if ~isempty(C.vib)
        lib = C.vib.lib;
        sg = lib_sigma(lib);
        switch C.vib.label
            case 'vrlo'
                gr = find(sg < n3.vib.lim(1));
            case 'vrmid'
                gr = find(sg >= n3.vib.lim(1) & sg < n3.vib.lim(2));
            case 'vrhi'
                gr = find(sg >= n3.vib.lim(2));
            case 'vrall'
                gr = 1:numel(sg);
            otherwise
                error('p3n_sensors:vib', 'unknown vibration group %s', C.vib.label);
        end
        Ss.vib_iv = gr(1 + min(floor(D.u_vib(1)*numel(gr)), numel(gr) - 1));
        Ss.vib = lib{Ss.vib_iv};
        Ss.vib_off = floor(D.u_vib(2)*size(Ss.vib, 2));
    end
    sens = [];
    return;
end
ie = D.ie;
t1 = k*dt;
dT = p.imu.temp.dT*min(max((t1 - D.t_loss)/p.outage.duration, 0), 1);
om = x(11:13);
gyro = om + ie.Sg*om + ie.bg0 + ie.cg*dT + Ss.bgm + p.imu.gyro.noise_density*sqrt(p.imu.rate)*D.Ngyro(:, k);
Ss.bgm = Ss.a_gm*Ss.bgm + Ss.s_gm*D.Ngm(:, k);
acc = f + ie.Sa*f + ie.ba0 + ie.ca*dT + p.imu.acc.noise_density*sqrt(p.imu.rate)*D.Nacc(:, k);
if ~isempty(Ss.vib)
    acc = acc + Ss.vib(:, 1 + mod(Ss.vib_off + k - 1, size(Ss.vib, 2)));   % replayed real vibration, one sample per step
end
Rt = quat2rot_hamilton(x(7:10));
head = atan2(Rt(2, 1), Rt(1, 1)) + p3.mag.heading_noise*D.Nh(k);
zb = [];
if mod(k, Ss.baro_every) == 0
    Ss.ib = Ss.ib + 1;
    zb = -x(3) + Ss.b_bar + Ss.s_bar*D.Nbaro(Ss.ib);
end
if k == Ss.k_loss
    Ss.s_e = x(1);                      % zone edge: the true along-track position at t_loss
end
zg = [];
zv = [];
if mod(k, Ss.gnss_every) == 0
    Ss.igs = Ss.igs + 1;
    Ss.beta = Ss.a_b*Ss.beta + Ss.s_b.*D.Nbeta(:, Ss.igs);
    if k < Ss.k_loss || (C.mis_on && x(1) < Ss.s_e)
        zg = x(1:3) + Ss.beta + Ss.gw.*D.Ngw(:, Ss.igs);
        zv = x(4:6) + Ss.s_gv*[1; 1; n3.gnss_vel.vert].*D.Ngv(:, Ss.igs);
    end
end
sens = struct('t', t1, 'k', k, 'gyro', gyro, 'acc', acc, 'head', head, 'zb', zb, 'zg', zg, 'zv', zv);
end

function [lib, sg] = vib_library(root, n3)
% Library of data/vib_real3.csv: one 3 x n block per vehicle and each vehicle's horizontal per-sample sigma
% sqrt(mean((a_k - a_k-1)^2) / 2) over x, y (as RV1 and env_run.m vib_lib). No persistent: loaded per call.
if isempty(root)
    lib = [];
    sg = [];
    return;
end
T = textscan(fileread(fullfile(root, 'data', n3.vib.file)), repmat('%f ', 1, n3.vib.n_cols), ...
    'Delimiter', ',', 'HeaderLines', 1);
iv = T{1};
nv = max(iv);
lib = cell(1, nv);
for i = 1:nv
    kk = iv == i;
    lib{i} = [T{2}(kk).'; T{3}(kk).'; T{4}(kk).'];
end
sg = lib_sigma(lib);
end

function sg = lib_sigma(lib)
sg = zeros(1, numel(lib));
for i = 1:numel(lib)
    sg(i) = sqrt(mean(mean(diff(lib{i}(1:2, :), 1, 2).^2, 2)/2));
end
end
