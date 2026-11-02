function X = a1c_prior(P)
%A1C_PRIOR Prior covariance of the A1b / A1c model (P.P0, extended by the accelerometer
%   scale / cross-axis states when P.scale_on, stage A1c; with P.mixed, stage B1g, the delta D1
%   prior P.sD1 on 18:19 and the delta D2 prior P.sD2 appended).
X = P.P0;
if isfield(P, 'scale_on') && P.scale_on
    X = blkdiag(X, P.scale_std^2*eye(4));
end
if isfield(P, 'mixed') && P.mixed
    X(18:19, 18:19) = diag(P.sD1.^2);       % stage B1g: delta D1 prior (replaces the drag scale)
    X = blkdiag(X, diag(P.sD2.^2));          % delta D2 prior
end
end
