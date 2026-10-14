function I = bnd_index()
%BND_INDEX State layout of the WP1 model (BND_F, BND_H) and of its error state.
%   I.x.<name>  indices in the full state (33): p, v, q (Hamilton, body->NED),
%               ba, bg (body), wm (mean wind, NED), wd (wind rate), wg (gust),
%               kd (drag scale per body axis), bm (magnetometer error, body,
%               unit field), beta (GNSS Gauss-Markov error, N, E)
%   I.e.<name>  indices in the error state (32): the same with the attitude as a
%               small world-frame rotation th (tilt_N, tilt_E, yaw_D)
%   I.names     labels of the error state
%   I.x_noq, I.e_noth  the states other than the attitude, in the same order
%               in both (x(I.x_noq) and dx(I.e_noth) are the same quantities)
%   I.nx, I.ne  sizes
k = 0;
for f = {'p', 3; 'v', 3; 'q', 4; 'ba', 3; 'bg', 3; 'wm', 3; 'wd', 3; 'wg', 3; 'kd', 3; 'bm', 3; 'beta', 2}.'
    I.x.(f{1}) = k + (1:f{2});
    k = k + f{2};
end
I.nx = k;
k = 0;
for f = {'p', 3; 'v', 3; 'th', 3; 'ba', 3; 'bg', 3; 'wm', 3; 'wd', 3; 'wg', 3; 'kd', 3; 'bm', 3; 'beta', 2}.'
    I.e.(f{1}) = k + (1:f{2});
    k = k + f{2};
end
I.ne = k;
I.x_noq = setdiff(1:I.nx, I.x.q);
I.e_noth = setdiff(1:I.ne, I.e.th);
I.names = {'p_N', 'p_E', 'p_D', 'v_N', 'v_E', 'v_D', 'tilt_N', 'tilt_E', 'yaw_D', ...
    'ba_x', 'ba_y', 'ba_z', 'bg_x', 'bg_y', 'bg_z', 'wm_N', 'wm_E', 'wm_D', ...
    'wd_N', 'wd_E', 'wd_D', 'wg_N', 'wg_E', 'wg_D', 'kd_x', 'kd_y', 'kd_z', ...
    'bm_x', 'bm_y', 'bm_z', 'beta_N', 'beta_E'};
end
