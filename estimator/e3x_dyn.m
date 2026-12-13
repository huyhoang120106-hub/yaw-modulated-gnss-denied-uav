function [F, a, om, fb] = e3x_dyn(x, gyro, acc, em)
%E3X_DYN Continuous error-state Jacobian F (39 x 39) of e3x at the nominal x (40), the nominal
%   acceleration a (NED), the corrected body rate om and the body specific force fb. As E3_DYN with the
%   mixed drag law (E3X_DRAG, em.dm; errors with id e3x_dyn:D2 if em.dm.D2 ~= em.D2) and the vertical mean wind x(ix.nwz) in the wind w3 = [wbar; wz] + gust.
if ~isequal(em.dm.D2, em.D2)
    error('e3x_dyn:D2', 'em.dm.D2 differs from em.D2: set both (E3X_MODEL makes them equal).');
end
ix = em.ix;
n = ix.n;
g = em.g;
m = em.m;
r = x(ix.nrest);                       % error-state layout 10:38 in nominal 11:39
ba = r(1:3); bg = r(4:6); wb = r(7:8); wg = r(9:11);
s = r(16); cc = r(17:18); kd = r(19:21);
q = x(ix.nq);
R = quat2rot_hamilton(q);
Sg = r(26:29);
wz = (gyro(3) - bg(3))/(1 + s);
uxy = [gyro(1) - bg(1) - cc(1)*wz; gyro(2) - bg(2) - cc(2)*wz];
om = [uxy - [Sg(1)*uxy(1) + Sg(2)*uxy(2); Sg(3)*uxy(1) + Sg(4)*uxy(2)]; wz];   % (I + S_g)^-1 to first order
[fd, Ab, Fkd, vr] = e3x_drag(x(ix.nv), R, [wb; x(ix.nwz)] + wg, em.dm, kd, em.jac_floor);
fb = [fd(1:2)/m; acc(3) - ba(3)];
% Jacobian
Sxy = diag([1 1 0]);
F = zeros(n);
F(ix.p, ix.v) = eye(3);
G = R*Sxy*Ab*R.'/m;
F(ix.v, ix.v) = G;
F(ix.v, ix.th) = -skew(R*fb) + G*skew(vr);
F(ix.v, ix.wbar) = -G(:, 1:2);
F(ix.v, ix.wz) = -G(:, 3);
F(ix.v, ix.wg) = -G;
F(ix.v, ix.kd) = R*Sxy*Fkd/m;
F(ix.v, ix.ba(3)) = -R(:, 3);
Ms = eye(2) - [Sg(1) Sg(2); Sg(3) Sg(4)];   % d om_xy / d u_xy
k1 = 1/(1 + s);
F(ix.th, ix.bg) = R*[-Ms, Ms*cc*k1; 0 0 -k1];
F(ix.th, ix.s) = R*[Ms*cc*wz*k1; -wz*k1];
F(ix.th, ix.c) = R*[-Ms*wz; 0 0];
F(ix.th, ix.Sg) = R*[-uxy(1) -uxy(2) 0 0; 0 0 -uxy(1) -uxy(2); 0 0 0 0];
tw = [em.tau_h; em.tau_h; em.tau_v];
F(ix.wg, ix.wg) = -diag(1./tw);
F(ix.beta, ix.beta) = -eye(3)/em.beta_tau;
a = [0; 0; g] + R*fb;
end

function S = skew(a)
S = [0, -a(3), a(2); a(3), 0, -a(1); -a(2), a(1), 0];
end
