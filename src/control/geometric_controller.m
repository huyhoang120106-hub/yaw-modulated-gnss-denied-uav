function [T, tau, Rd] = geometric_controller(xc, ref, psi_d, psi_dot_d, P)
%GEOMETRIC_CONTROLLER SE(3) tracking controller (Lee, Leok & McClamroch, 2010).
%   [T, tau, Rd] = GEOMETRIC_CONTROLLER(xc, ref, psi_d, psi_dot_d, P) uses the
%   state estimate xc (fields p, v, R, omega, wind; wind is 3x1, world frame)
%   to track the reference ref (p, v, a) with commanded heading psi_d.
%   With P.ctrl.drag_ff the estimated rotor drag R*D*R'*(v - wind) is
%   cancelled in the desired force, which is where the wind estimate enters.

qp = P.quad;
cp = P.ctrl;
m = qp.m;

Kp = m*diag(cp.wn_pos.^2);
Kv = m*diag(2*cp.zeta_pos*cp.wn_pos);
KR = qp.J*diag(cp.wn_att.^2);
KW = qp.J*diag(2*cp.zeta_att*cp.wn_att);

ep = xc.p - ref.p;
ev = xc.v - ref.v;
Fd = -Kp*ep - Kv*ev + m*(ref.a + [0; 0; P.g]);
if cp.drag_ff
    Fd = Fd + m*xc.R*(P.est.drag*(xc.R'*(xc.v - xc.wind)));
end

T = Fd'*xc.R(:, 3);
T = min(max(T, qp.T_min), qp.T_max);

b3 = Fd/norm(Fd);
b1c = [cos(psi_d); sin(psi_d); 0];
b2 = cross(b3, b1c);
b2 = b2/norm(b2);
b1 = cross(b2, b3);
Rd = [b1, b2, b3];

omega_d = Rd'*[0; 0; psi_dot_d];
eR = 0.5*vee(Rd'*xc.R - xc.R'*Rd);
eW = xc.omega - xc.R'*Rd*omega_d;
tau = -KR*eR - KW*eW + cross(xc.omega, qp.J*xc.omega);
tau = max(min(tau, qp.tau_max), -qp.tau_max);
end
