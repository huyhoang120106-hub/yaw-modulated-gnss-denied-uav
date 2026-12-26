function ix = e3_index()
%E3_INDEX State layout of E0-3D (stage B3b): the E0-std states in 3D.
%   Error state (38): p 1:3, v 4:6, attitude error th 7:9 (NED, R = (I + [th]x) R_hat), b_a
%   10:12, b_g 13:15, mean wind 16:17 (N, E), gust 18:20 (NED, first-order Gauss-Markov), GNSS
%   error 21:23, baro bias 24, gyro z scale s 25, x / y gyro response to the z rate c 26:27,
%   drag scale kd 28:30 (consider), accelerometer x / y scale + cross-axis Sa 31:34
%   (consider), gyro x / y scale + cross-axis Sg 35:38 (consider).
%   Nominal vector (39): the same with the quaternion [w x y z] (4) in place of th.
ix.p = 1:3; ix.v = 4:6; ix.th = 7:9; ix.ba = 10:12; ix.bg = 13:15; ix.wbar = 16:17;
ix.wg = 18:20; ix.beta = 21:23; ix.bb = 24; ix.s = 25; ix.c = 26:27; ix.kd = 28:30;
ix.Sa = 31:34; ix.Sg = 35:38;
ix.n = 38;
ix.consider = [ix.kd, ix.Sa, ix.Sg];
% nominal positions
ix.np = 1:3; ix.nv = 4:6; ix.nq = 7:10;
ix.nrest = 11:39;                       % = error states 10:38
end
