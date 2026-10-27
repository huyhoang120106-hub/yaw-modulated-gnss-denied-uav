function [x, f_body, wg] = wpn_truth_step(x, w_cmd, wbar, Rw, D, tm, ng)
%WPN_TRUTH_STEP Advance the 2D truth over one filter step with the horizontal Dryden gust.
%   [x, f_body, wg] = WPN_TRUTH_STEP(x, w_cmd, wbar, Rw, D, tm, ng), as P2D_TRUTH_STEP
%   but x = [p; v; theta; psi; xg] (10x1) with the Dryden state xg (3x1, WPN_DRYDEN2 D)
%   and the gust wg = Rw D.C xg (N-E); Rw (2x2) the mean-wind frame (along, across).
%   ng (3 x tm.n_sub) standard normal samples. wg: gust at the end of the step.
h = tm.h;
d0 = tm.drag.d0;
D1 = tm.drag.D1;
D2 = tm.drag.D2;
p = x(1:2);
v = x(3:4);
th = x(5:6);
psi = x(7);
xg = x(8:10);
wxy = [-w_cmd(2); w_cmd(1)];
RC = Rw*D.C;
for k = 1:tm.n_sub
    c = cos(psi);
    s = sin(psi);
    R = [c, -s; s, c];
    vr = R.'*(v - wbar - RC*xg);
    fd = -(d0 + D1*vr + sqrt(vr.'*vr)*(D2*vr));
    v = v + h*(tm.g*th + R*fd/tm.m);
    p = p + h*v;
    th = th + h*(R*wxy);
    psi = psi + h*w_cmd(3);
    xg = D.Phi*xg + D.L*ng(:, k);
end
x = [p; v; th; psi; xg];
wg = RC*xg;
R = rot2d(psi);
fd = p2d_drag(R.'*(v - wbar - wg), tm.drag);
f_body = [fd/tm.m; -tm.g*sqrt(1 + th.'*th)];
end
