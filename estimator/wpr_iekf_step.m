function [x, Pxi] = wpr_iekf_step(x, Pxi, gyro, z_am, z_gnss, em)
%WPR_IEKF_STEP One step of the 2D right-invariant "imperfect" IEKF (E4, B3 analogue).
%   [x, Pxi] = WPR_IEKF_STEP(x, Pxi, gyro, z_am, z_gnss, em). The heading and the
%   world-frame 2-vectors u in ix.world (v, p, tilt, mean wind, gust) form an
%   element of SE_5(2); the other states are Euclidean. Error (estimate vs truth):
%     xi_psi = psi_hat - psi,  xi_u = u_hat - R(xi_psi) u,  xi = x_hat - x otherwise,
%   so xi = T(x_hat) dx to first order, T = I + N, N(u, psi) = -J u_hat,
%   J = [0 -1; 1 0], N^2 = 0 and T^-1 = I - N. Pxi is the covariance of xi.
%   Time update: Phi_xi = T(x+) Phi T(x)^-1 (Phi = WPR_JAC), noise T Qd T'.
%   Update: H_xi = H T^-1; the correction c = K r is applied through the group
%   exponential: psi += c_psi, u = R(c_psi) u + V(c_psi) c_u, others += c.
%   The EKF-coordinate covariance is T^-1 Pxi T^-T (WPR_IEKF_COV).
ix = wpr_index();
Phi = wpr_jac(x, gyro, em);
Ti0 = tinv(x, ix);
x = wpr_fx(x, gyro, em);
T1 = eye(ix.n) - (tinv(x, ix) - eye(ix.n));
Pxi = (T1*Phi*Ti0)*Pxi*(T1*Phi*Ti0).' + T1*em.Qd*T1.';
Pxi = (Pxi + Pxi.')/2;
[h, H, Rm] = wpr_meas(x, em, 'accmag');
r = z_am - h;
r(3) = wrap_pi(r(3));
[x, Pxi] = update(x, Pxi, r, H*tinv(x, ix), Rm, ix);
if ~isempty(z_gnss)
    [h, H, Rm] = wpr_meas(x, em, 'gnss');
    [x, Pxi] = update(x, Pxi, z_gnss - h, H*tinv(x, ix), Rm, ix);
end
end

function Ti = tinv(x, ix)
% T(x)^-1 = I - N(x).
Ti = eye(ix.n);
for i = 1:numel(ix.world)
    u = ix.world{i};
    Ti(u, ix.psi) = [-x(u(2)); x(u(1))];
end
end

function [x, P] = update(x, P, r, Hxi, Rm, ix)
% Kalman update in xi coordinates, correction through the exponential map.
PHt = P*Hxi.';
K = PHt/(Hxi*PHt + Rm);
c = K*r;
IKH = eye(ix.n) - K*Hxi;
P = IKH*P*IKH.' + K*Rm*K.';
P = (P + P.')/2;
ph = c(ix.psi);
if abs(ph) > 1e-9
    V = [sin(ph), -(1 - cos(ph)); 1 - cos(ph), sin(ph)]/ph;
else
    V = eye(2);
end
Rc = rot2d(ph);
xo = x;
x = xo + c;
x(ix.psi) = xo(ix.psi) + ph;
for i = 1:numel(ix.world)
    u = ix.world{i};
    x(u) = Rc*xo(u) + V*c(u);
end
end
