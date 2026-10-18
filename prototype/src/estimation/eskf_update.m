function [est, nis] = eskf_update(est, r, H, Rm)
%ESKF_UPDATE Kalman update with innovation r = y - h(x), Jacobian H, noise Rm.
%   Uses the Joseph form, injects the error estimate into the nominal state
%   and returns the normalised innovation squared (NIS).
n = est.ix.n;
S = H*est.P*H' + Rm;
K = (est.P*H')/S;
dx = K*r;
est.x = eskf_inject(est.x, dx, est.ix);
IKH = eye(n) - K*H;
est.P = IKH*est.P*IKH' + K*Rm*K';
est.P = 0.5*(est.P + est.P');
nis = r'*(S\r);
end
