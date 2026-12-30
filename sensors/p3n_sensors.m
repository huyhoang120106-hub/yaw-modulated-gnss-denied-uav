function [sens, Ss] = p3n_sensors(Ss, x, f, k, D, C)
%P3N_SENSORS Sensor block of one S5 3D flight (S5_design.md Section 3): the B3 block of P3_MISSION
%   (p3_mission.m:233-254: IMU with errors, heading, barometer, GNSS position) plus 3-axis real vibration
%   on the accelerometer, GNSS velocity (Doppler) at each fix, and the zone rule of wpn_simulate.m:1027.
%     [~, Ss] = P3N_SENSORS([], [], [], 0, D, C)     initialise the sensor state (sens = [])
%     [sens, Ss] = P3N_SENSORS(Ss, x, f, k, D, C)  sample k (1-based, after the truth step to time k dt)
%   x truth (17 x 1: p, v, q, omega, Om) and f the specific force of the last truth substep: truth enters
%   only here, in the sensors, never in the estimator. D = P3N_DRAW_RUN. C: p, p3, n3 (P3N_PARAMS),
%   mis_on (logical: the mission zone rule is active), vib ([] = no vibration, or struct lib, sg, label:
%   'vrlo' | 'vrmid' | 'vrhi' | 'vrall', the group of the segment's table column vib).
%   lib and sg (horizontal per-sample sigma per vehicle) both come from [lib, sg] = P3N_VIB_LIB(root, n3).
%   Contract for the mission (T-M): initialise once per flight with k = 0 (first output unused), then call
%   once per 200 Hz controller step with k = 1, 2, ... (k = step index + 1, after the truth step to time k dt),
%   x the truth state AFTER the step, f the specific force of its last substep, and pass the returned Ss back.
%   D must come from P3N_DRAW_RUN (D.t_loss is read; T-M must not change it after init).
%   sens: t, k, gyro (3), acc (3), head, zb ([] or 1), zg ([] or 3), zv ([] or 3, NED m/s), zm ([] or 3: calibrated 3-axis
%   magnetometer [uT] in the body frame, only when C.pl (the truth platform, for the motor-current fraction) is given and
%   k is a multiple of Ss.mag_every = imu rate / n3.mag.rate; hard iron removed; T-S2).
%   Ss.s_e = the true x(1) at k_loss (zone edge); Ss.vib_iv, Ss.vib_off the replayed vehicle and offset.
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
    Ss.mag_every = round(p.imu.rate/n3.mag.rate);
    Ss.im = 0;
    Ss.s_mag = n3.mag.noise_range(1) + D.u_mag*diff(n3.mag.noise_range);
    Ss.vib_iv = 0;
    Ss.vib_off = 0;
    Ss.vib = [];
    if ~isempty(C.vib)
        lib = C.vib.lib;
        sg = C.vib.sg;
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
zm = [];
if isfield(C, 'pl') && mod(k, Ss.mag_every) == 0
    % calibrated magnetometer (T-S2): the P3_MAG field in the body frame, R' B, with the hard iron removed (as after a PX4
    % ground calibration); soft iron, the motor-current term of the true rotors and white noise stay, then the LSB / range of P3_MAG
    Ss.im = Ss.im + 1;
    [~, ~, cr] = p3_rotor(x(14:17), C.pl);
    Dm = D;
    Dm.b_hi = zeros(size(D.b_hi));
    if isfield(C, 'mag_clean') && C.mag_clean
        Dm.S_si = zeros(size(D.S_si));      % run fc: a perfectly calibrated magnetometer (white noise and the LSB stay)
        Dm.k_mc = zeros(size(D.k_mc));
    end
    [~, m0] = p3_mag(Rt, mean(cr), Dm, p3);
    m0 = m0 + Ss.s_mag*D.Nm(:, Ss.im);
    zm = max(min(p3.mag.lsb*round(m0/p3.mag.lsb), p3.mag.range), -p3.mag.range);
end
sens = struct('t', t1, 'k', k, 'gyro', gyro, 'acc', acc, 'head', head, 'zb', zb, 'zg', zg, 'zv', zv, 'zm', zm);
end
