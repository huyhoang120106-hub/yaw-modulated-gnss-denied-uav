function Xs = wpr_rts(Xf, Xp, Pf, Pp, G, em, n)
%WPR_RTS Rauch-Tung-Striebel smoother on stored EKF quantities (E1).
%   Xs = WPR_RTS(Xf, Xp, Pf, Pp, G, em, n): columns 1..n of the stored filter
%   (column 1 = filtered state at t_loss, column j the step after column j - 1),
%   G (3 x n - 1) the gyro readings of the steps 2..n. The transition of step j
%   is WPR_JAC at the filtered state of column j - 1 (as in WPR_EKF_STEP):
%     C = Pf(j) Phi(j+1)' Pp(j+1)^-1,  xs(j) = xf(j) + C (xs(j+1) - xp(j+1)).
%   Xs(:, n) = Xf(:, n): the current estimate is the filtered one.
Phi = wpr_jac_cols(Xf(:, 1:n - 1), G(:, 1:n - 1), em);
Xs = Xf(:, 1:n);
for j = n - 1:-1:1
    C = (Pf(:, :, j)*Phi(:, :, j).')/Pp(:, :, j + 1);
    Xs(:, j) = Xf(:, j) + C*(Xs(:, j + 1) - Xp(:, j + 1));
end
end
