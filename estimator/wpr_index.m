function ix = wpr_index()
%WPR_INDEX State layout of the WP-R estimators (23 states, N-E frame).
%   The Phase 2 EKF state (P2D_EKF_INDEX, 1:18) plus constants drawn by the truth:
%   s (19) gyro z scale factor, c (20:21) x, y gyro response to the yaw rate
%   (S_xz, S_yz), kd (22:23) drag scale on the estimator's D2 (x, y).
%   ix.world lists the world-frame 2-vectors (v, p, tilt, mean wind, gust) that
%   the invariant filter (WPR_IEKF_STEP) rotates with the heading.
ix = p2d_ekf_index();
ix.s = 19;
ix.c = 20:21;
ix.kd = 22:23;
ix.n = 23;
ix.world = {ix.v, ix.p, ix.th, ix.wbar, ix.wg};
ix.names = [ix.names, {'s_zz', 'c_xz', 'c_yz', 'kd_x', 'kd_y'}];
end
