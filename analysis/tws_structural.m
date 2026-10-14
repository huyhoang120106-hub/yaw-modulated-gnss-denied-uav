function d = tws_structural(x0, names)
%TWS_STRUCTURAL Directions of the TWS model that no on-board sensor can fix.
%   d = TWS_STRUCTURAL(x0, names), state coordinates of TWS_STATE_NAMES at x0:
%     d.pos  horizontal position p_N, p_E (n x 2)
%     d.off  ground velocity and wind shifted together (absolute wind), N, E, D (n x 3)
%     d.yaw  the whole scene turned about the vertical: p, v, w, wd turned,
%            attitude turned in yaw, body biases unchanged (n x 1, unit);
%            unobservable without a heading reference
%   Columns are unit vectors.
n = numel(names);
idx = @(nm) find(strcmp(names, nm));
q0 = x0(7:10)/norm(x0(7:10));
e = @(i) full(sparse(i, 1, 1, n, 1));
d.pos = [e(idx('p_N')), e(idx('p_E'))];
d.off = zeros(n, 3);
c = 'NED';
for k = 1:3
    d.off([idx(['v_' c(k)]), idx(['w_' c(k)])], k) = 1/sqrt(2);
end
ez = [0; 0; 1];
yaw = zeros(n, 1);
yaw(1:3) = cross(ez, x0(1:3));
yaw(4:6) = cross(ez, x0(4:6));
yaw(7:10) = quat_mult([0; ez], q0)/2;
yaw(17:19) = cross(ez, x0(17:19));
if n > 19
    yaw(20:22) = cross(ez, x0(20:22));
end
d.yaw = yaw/norm(yaw);
end
