function [fbar, Rg] = wpg_drag_ut(vr, Sig, dm)
%WPG_DRAG_UT Gust-averaged drag and the gust-induced drag covariance (G1).
%   [fbar, Rg] = WPG_DRAG_UT(vr, Sig, dm): with v_r ~ N(vr, Sig) (2 x 2, body
%   frame), fbar = E[f_d(v_r)] by the unscented transform over v_r (5 points,
%   kappa = 1, n + kappa = 3, weights 1/3 and 1/6; Julier's original form, beta = 0),
%   f_d = P2D_DRAG with dm. Rg = the transform's covariance of f_d minus its
%   linear part A Sig A' (A = P2D_DRAG Jacobian at vr), projected onto the
%   positive semidefinite cone [N^2]. Sig = 0 gives fbar = f_d(vr) to rounding
%   and Rg = 0.
[f0, A] = p2d_drag(vr, dm);
[V, E] = eig((Sig + Sig.')/2);
L = V*diag(sqrt(3*max(diag(E), 0)));
F = zeros(2, 5);
F(:, 1) = f0;
for j = 1:2
    F(:, 1 + j) = p2d_drag(vr + L(:, j), dm);
    F(:, 3 + j) = p2d_drag(vr - L(:, j), dm);
end
W = [1/3, 1/6, 1/6, 1/6, 1/6];
fbar = F*W.';
dF = F - fbar;
C = (dF.*W)*dF.';
Rg = C - A*Sig*A.';
Rg = (Rg + Rg.')/2;
[V, E] = eig(Rg);
Rg = V*diag(max(diag(E), 0))*V.';
end
