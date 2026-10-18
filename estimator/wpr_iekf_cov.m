function P = wpr_iekf_cov(x, Pxi)
%WPR_IEKF_COV Covariance of the IEKF in EKF error coordinates: P = T^-1 Pxi T^-T.
%   P = WPR_IEKF_COV(x, Pxi), see WPR_IEKF_STEP.
ix = wpr_index();
Ti = eye(ix.n);
for i = 1:numel(ix.world)
    u = ix.world{i};
    Ti(u, ix.psi) = [-x(u(2)); x(u(1))];
end
P = Ti*Pxi*Ti.';
end
