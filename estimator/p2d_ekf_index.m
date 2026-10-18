function ix = p2d_ekf_index()
%P2D_EKF_INDEX State layout of the Phase 2 EKF (18 states, N-E frame).
%   p (1:2) position, v (3:4) ground velocity, th (5:6) tilt (horizontal
%   thrust acceleration / g), psi (7) heading, ba (8:9) accelerometer bias
%   x, y (body), bg (10:12) gyro bias x, y, z (body), wbar (13:14) mean wind,
%   wg (15:16) gust, beta (17:18) GNSS Gauss-Markov error.
ix.p = 1:2;
ix.v = 3:4;
ix.th = 5:6;
ix.psi = 7;
ix.ba = 8:9;
ix.bg = 10:12;
ix.wbar = 13:14;
ix.wg = 15:16;
ix.beta = 17:18;
ix.n = 18;
ix.names = {'p_N', 'p_E', 'v_N', 'v_E', 'th_N', 'th_E', 'psi', 'ba_x', 'ba_y', ...
    'bg_x', 'bg_y', 'bg_z', 'wbar_N', 'wbar_E', 'wg_N', 'wg_E', 'beta_N', 'beta_E'};
end
