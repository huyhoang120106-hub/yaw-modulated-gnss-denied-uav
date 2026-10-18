function [x, P, nis] = ekf_update(x, P, r, H, Rm)
%EKF_UPDATE Kalman measurement update in Joseph form.
%   [x, P, nis] = EKF_UPDATE(x, P, r, H, Rm), r = z - h(x) the innovation
%   (angles already wrapped), H the measurement Jacobian, Rm its noise.
%   nis = r' S^-1 r, S = H P H' + Rm.
PHt = P*H.';
S = H*PHt + Rm;
K = PHt/S;
x = x + K*r;
IKH = eye(numel(x)) - K*H;
P = IKH*P*IKH.' + K*Rm*K.';
P = (P + P.')/2;
if nargout > 2
    nis = r.'*(S\r);
end
end
