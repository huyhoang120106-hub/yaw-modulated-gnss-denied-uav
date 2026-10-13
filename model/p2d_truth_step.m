function [x, f_body] = p2d_truth_step(x, w_cmd, wbar, tm, ng)
%P2D_TRUTH_STEP Advance the 2D truth over one filter step.
%   [x, f_body] = P2D_TRUTH_STEP(x, w_cmd, wbar, tm, ng)
%   x = [p; v; theta; psi; wg] (9x1): position and ground velocity (N, E),
%   tilt theta (horizontal thrust acceleration / g, N-E), heading psi, gust wg.
%     p' = v
%     v' = g theta + R(psi) f_d(R(psi)'(v - wbar - wg))/m
%     theta' = R(psi) [-wy; wx],   psi' = wz     (linearised attitude)
%     wg: Ornstein-Uhlenbeck per axis (tm.gust_a, tm.gust_s per sub-step)
%   w_cmd = body rates [wx; wy; wz], held over the step. tm from
%   P2D_TRUTH_MODEL; ng (2 x tm.n_sub) standard normal gust samples.
%   f_body = specific force in the body frame at the end of the step (3x1):
%   drag/m in x-y, minus the thrust acceleration g*sqrt(1 + |theta|^2) in z.
h = tm.h;
d0 = tm.drag.d0;
D1 = tm.drag.D1;
D2 = tm.drag.D2;
p = x(1:2);
v = x(3:4);
th = x(5:6);
psi = x(7);
wg = x(8:9);
wxy = [-w_cmd(2); w_cmd(1)];
for k = 1:tm.n_sub
    % ROT2D and P2D_DRAG written out: this loop is the inner loop of the Monte Carlo.
    c = cos(psi);
    s = sin(psi);
    R = [c, -s; s, c];
    vr = R.'*(v - wbar - wg);
    fd = -(d0 + D1*vr + sqrt(vr.'*vr)*(D2*vr));
    v = v + h*(tm.g*th + R*fd/tm.m);
    p = p + h*v;
    th = th + h*(R*wxy);
    psi = psi + h*w_cmd(3);
    wg = tm.gust_a*wg + tm.gust_s*ng(:, k);
end
x = [p; v; th; psi; wg];
R = rot2d(psi);
fd = p2d_drag(R.'*(v - wbar - wg), tm.drag);
f_body = [fd/tm.m; -tm.g*sqrt(1 + th.'*th)];
end
