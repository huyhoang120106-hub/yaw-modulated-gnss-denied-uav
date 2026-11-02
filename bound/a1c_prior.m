function X = a1c_prior(P)
%A1C_PRIOR Prior covariance of the A1b / A1c model (P.P0, extended by the accelerometer
%   scale / cross-axis states when P.scale_on, stage A1c).
X = P.P0;
if isfield(P, 'scale_on') && P.scale_on
    X = blkdiag(X, P.scale_std^2*eye(4));
end
end
