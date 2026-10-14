function [A, H] = bnd_lin(x, u, m, sensors, eps)
%BND_LIN Error-state Jacobians of the WP1 model at the nominal point (x, u).
%   [A, H] = BND_LIN(x, u, m, sensors, eps): A (32 x 32) with d(dx)/dt = A dx,
%   H with dy = H dx for BND_H(., u, m, sensors). Error state as BND_INDEX: the
%   true state is x (+) dx, with the attitude q = exp(th) * q_hat (small
%   world-frame rotation th) and plain differences for the other states.
%   The derivative of th is 2 vec(dq'), dq = q * q_hat^-1:
%   dq' = q' * q_hat^-1 + q * (q_hat^-1)'. Central differences of step eps.
I = m.I;
x = x(:);
f0 = bnd_f(x, u, m);
qh = x(I.x.q);
qhc = [qh(1); -qh(2:4)];
qhc_dot = [f0(I.x.q(1)); -f0(I.x.q(2:4))];
A = zeros(I.ne);
if nargin < 4 || isempty(sensors)
    H = zeros(0, I.ne);
    sensors = {};
else
    H = zeros(numel(bnd_h(x, u, m, sensors)), I.ne);
end
for j = 1:I.ne
    d = zeros(I.ne, 1);
    d(j) = eps;
    [ep, yp] = err_rate(x, d, u, m, sensors, f0, qhc, qhc_dot);
    [em, ym] = err_rate(x, -d, u, m, sensors, f0, qhc, qhc_dot);
    A(:, j) = (ep - em)/(2*eps);
    if ~isempty(sensors)
        H(:, j) = (yp - ym)/(2*eps);
    end
end
end

function [e, y] = err_rate(xh, d, u, m, sensors, f0, qhc, qhc_dot)
% Error-state derivative and measurement at x = xh (+) d.
I = m.I;
x = bnd_retract(xh, d, I);
f = bnd_f(x, u, m);
e = zeros(I.ne, 1);
e(I.e_noth) = f(I.x_noq) - f0(I.x_noq);
dq = quat_mult(f(I.x.q), qhc) + quat_mult(x(I.x.q), qhc_dot);
e(I.e.th) = 2*dq(2:4);
y = [];
if ~isempty(sensors)
    y = bnd_h(x, u, m, sensors);
end
end
