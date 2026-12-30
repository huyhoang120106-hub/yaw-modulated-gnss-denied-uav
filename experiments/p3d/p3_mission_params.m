function mp = p3_mission_params(p, p3)
%P3_MISSION_PARAMS Settings of the stage B3 3D mission and controller (B3a_criteria.md).
pl = p3.plat(1);                    % SOURCE: SK8-X, the B3 main platform (P3D Step 1)
mp.pl = pl;
mp.h = 2.5e-3;                      % [s] NUMERIC: RK4 truth step (checked against 1 ms, A6)
mp.dt = 1/p.imu.rate;               % [s] SOURCE: controller / IMU rate 200 Hz (CB Table II)
mp.alt = p3.wind.altitude;          % [m] SOURCE: flight altitude = the Dryden altitude (20 m, P3D)
mp.v = 5;                           % [m/s] SOURCE: P2 mission speed (PX4 MPC_XY_CRUISE default)
mp.va_max = 14.7;                   % [m/s] SOURCE: P2 criteria rev. 1 (PX4 45 deg tilt limit)
c.Kp_h = 0.64;                      % [1/s^2] SOURCE: the 2D controller gains (omega 0.8, zeta 0.9)
c.Kd_h = 1.44;                      % [1/s] SOURCE: as above
c.Kp_z = 1.0;                       % [1/s^2] NUMERIC: vertical position gain (criteria)
c.Kd_z = 2.0;                       % [1/s] NUMERIC: vertical velocity gain (criteria)
c.K_R = 3;                          % [1/s] NUMERIC: attitude gain (criteria)
c.K_w = 8;                          % [1/s] NUMERIC: rate gain (criteria)
c.tilt_max = pi/4;                  % [rad] SOURCE: PX4 MPC_TILTMAX_AIR default 45 deg
c.yawrate_max = 45*pi/180;          % [rad/s] SOURCE: PX4 MPC_YAWRAUTO_MAX default 45 deg/s (B3a fix)
Th = pl.m*p.g/4;
[T0, Q0] = p3_rotor(p3_speed(Th, pl), pl);
c.kq = Q0/T0;                       % [m] SOURCE: computed, [TM] torque / thrust at hover
Mx = [ones(1, 4); -pl.r(2, :); pl.r(1, :); c.kq*pl.s];
c.Mi = inv(Mx);                     % SOURCE: computed, mixer inverse (rotor geometry)
c.T_min = 0.05*Th;                  % [N] NUMERIC: rotor thrust floor (no reverse thrust)
c.T_max = pl.tab.T(end);            % [N] SOURCE: [TM] thrust at 100 % throttle
mp.c = c;
mp.cal_sweep = 2;                   % [-] SOURCE: E0-std take-off calibration cycles (wpn_params n.esc.cal_sweep)
mp.log_dt = 1;                      % [s] NUMERIC: log interval
end
