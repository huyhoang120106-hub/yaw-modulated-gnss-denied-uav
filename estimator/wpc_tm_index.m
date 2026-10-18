function ix = wpc_tm_index()
%WPC_TM_INDEX State layout of the truth-model PCRB (WP-C, 40 states).
%   p (1:2), v (3:4), tilt (5:6), heading (7), mean wind (8:9), gust (10:11), GNSS
%   error (12:13), accelerometer turn-on bias x, y (14:15), accelerometer
%   temperature coefficient x, y (16:17), S_a rows x, y column-major (18:23:
%   S11 S21 S12 S22 S13 S23), gyro turn-on bias (24:26), gyro Gauss-Markov bias
%   (27:29), S_g column-major (30:38), drag scale kd (39:40).
ix.p = 1:2;
ix.v = 3:4;
ix.th = 5:6;
ix.psi = 7;
ix.wbar = 8:9;
ix.wg = 10:11;
ix.beta = 12:13;
ix.ba0 = 14:15;
ix.ca = 16:17;
ix.Sa = 18:23;
ix.bg0 = 24:26;
ix.bgm = 27:29;
ix.Sg = 30:38;
ix.kd = 39:40;
ix.n = 40;
end
