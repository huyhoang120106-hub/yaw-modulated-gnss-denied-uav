function N = wpc_null(tau)
%WPC_NULL Analytic null space of the post-loss system (23 states, WPR_INDEX), 23 x 4.
%   N = WPC_NULL(tau), tau = time since t_loss [s]. With the magnetometer and the
%   yaw sweeps the unobservable directions are (analysis/tilt_wind_sep.md, case
%   T2 with magnetometer, "2 pos + 2 off"): a translation of the position, and a
%   common offset of ground velocity and mean wind, which moves the position by
%   tau times the offset:
%     N(:, i)     = [p: e_i]
%     N(:, 2 + i) = [p: tau e_i, v: e_i, wbar: e_i],  i = 1, 2.
ix = wpr_index();
N = zeros(ix.n, 4);
N(ix.p, 1:2) = eye(2);
N(ix.p, 3:4) = tau*eye(2);
N(ix.v, 3:4) = eye(2);
N(ix.wbar, 3:4) = eye(2);
end
