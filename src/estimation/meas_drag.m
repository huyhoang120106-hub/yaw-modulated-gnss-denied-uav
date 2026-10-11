function [h, H] = meas_drag(x, D)
%MEAS_DRAG Rotor-drag model of the horizontal accelerometer channels.
%   h = S*(-D*R'*(v - [w; 0]) + ba), S = [I2 0].
%   The horizontal specific force of a quadrotor is dominated by rotor drag,
%   so it measures the air-relative velocity in the body frame plus the
%   accelerometer bias. With fixed heading R'*[w; 0] is constant in the body
%   frame, like ba, and the two cannot be told apart; yaw motion rotates the
%   wind in the body frame and separates them.
ix = eskf_index();
E = [eye(2); 0, 0];
u = x.R'*(x.v - E*x.w);
z = -D*u + x.ba;
h = z(1:2);
H = zeros(2, ix.n);
DRt = D*x.R';
A = -DRt;
H(:, ix.v) = A(1:2, :);
B = -D*skew(u);
H(:, ix.th) = B(1:2, :);
H(:, ix.ba) = [eye(2), zeros(2, 1)];
C = DRt*E;
H(:, ix.w) = C(1:2, :);
end
