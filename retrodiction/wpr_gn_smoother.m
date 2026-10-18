function [X, P_end, info] = wpr_gn_smoother(x0, P0, X, G, Zm, em, opt)
%WPR_GN_SMOOTHER Gauss-Newton (iterated Kalman) smoother of the MAP path on a window.
%   [X, P_end, info] = WPR_GN_SMOOTHER(x0, P0, X, G, Zm, em, opt)
%   Window: states at columns 1..N+1 of X (column 1 at the window start), the
%   initial iterate. Prior on column 1: N(x0, P0). Column j+1 = WPR_FX(column j,
%   G(:, j)) + process noise (em.Qd); accelerometer and heading Zm(:, j)
%   (3 x N) measure column j + 1 (WPR_MEAS_COLS). MAP cost
%     J = |x1 - x0|^2_P0^-1 + sum |d_j|^2_Q+ + sum |z_j - h(x_j+1)|^2_R^-1,
%   d_j = WPR_FX(x_j) - x_j+1; Q+ inverts the positive diagonal entries of Qd
%   only (the components without process noise are constraints; a full
%   Gauss-Newton step satisfies the linear ones and makes the others second order).
%   One iteration: Kalman filter and RTS on the error dx of the problem
%   linearized at X (the iterated Kalman smoother), then X + alpha dx.
%   opt.mode 'passes': opt.passes iterations, full steps (E2, E3).
%   opt.mode 'converge': step halving (up to opt.max_halving) while the cost
%   rises, stop when the relative cost change < opt.tol or after opt.max_iter (E5).
%   P_end: covariance of the last column from the last forward pass.
%   info.cost (cost before each iteration and at the end), info.iter, info.time.
t0 = tic;
n = size(X, 1);
N = size(X, 2) - 1;
q = diag(em.Qd);
Qi = zeros(n, 1);
Qi(q > 0) = 1./q(q > 0);
P0i = inv(P0);
if strcmp(opt.mode, 'passes')
    n_iter = opt.passes;
else
    n_iter = opt.max_iter;
end
info.cost = zeros(1, 0);
J = cost(X);
for it = 1:n_iter
    info.cost(end + 1) = J;
    [dX, P_end] = step(X);
    if strcmp(opt.mode, 'passes')
        X = X + dX;
        J = cost(X);
        continue;
    end
    alpha = 1;
    Xt = X + dX;
    Jt = cost(Xt);
    nh = 0;
    while Jt > J && nh < opt.max_halving
        alpha = alpha/2;
        Xt = X + alpha*dX;
        Jt = cost(Xt);
        nh = nh + 1;
    end
    if Jt > J
        break;
    end
    rel = (J - Jt)/max(J, eps);
    X = Xt;
    J = Jt;
    if rel < opt.tol
        break;
    end
end
info.cost(end + 1) = J;
info.iter = numel(info.cost) - 1;
info.time = toc(t0);

    function Jc = cost(Xc)
        % MAP cost of the path Xc (see the help).
        e0 = Xc(:, 1) - x0;
        d = wpr_fx(Xc(:, 1:N), G, em) - Xc(:, 2:N + 1);
        [Z, ~, Rd] = wpr_meas_cols(Xc(:, 2:N + 1), em);
        r = Zm - Z;
        r(3, :) = wrap_pi(r(3, :));
        Jc = e0.'*P0i*e0 + sum(Qi.'*(d.^2)) + sum(sum(r.^2./Rd));
    end

    function [dX, Pn] = step(Xc)
        % Kalman filter and RTS on the error of the problem linearized at Xc.
        Phi = wpr_jac_cols(Xc(:, 1:N), G, em);
        d = wpr_fx(Xc(:, 1:N), G, em) - Xc(:, 2:N + 1);
        [Z, H, Rd] = wpr_meas_cols(Xc(:, 2:N + 1), em);
        r = Zm - Z;
        r(3, :) = wrap_pi(r(3, :));
        mf = zeros(n, N + 1);
        mp = zeros(n, N + 1);
        Pf = zeros(n, n, N + 1);
        Pp = zeros(n, n, N + 1);
        m = x0 - Xc(:, 1);
        P = P0;
        mf(:, 1) = m;
        Pf(:, :, 1) = P;
        Q = em.Qd;
        I = eye(n);
        for j = 1:N
            F = Phi(:, :, j);
            m = F*m + d(:, j);
            P = F*P*F.' + Q;
            mp(:, j + 1) = m;
            Pp(:, :, j + 1) = P;
            Hj = H(:, :, j);
            Rj = diag(Rd(:, j));
            PHt = P*Hj.';
            K = PHt/(Hj*PHt + Rj);
            m = m + K*(r(:, j) - Hj*m);
            IKH = I - K*Hj;
            P = IKH*P*IKH.' + K*Rj*K.';
            P = (P + P.')/2;
            mf(:, j + 1) = m;
            Pf(:, :, j + 1) = P;
        end
        Pn = P;
        dX = mf;
        for j = N:-1:1
            C = (Pf(:, :, j)*Phi(:, :, j).')/Pp(:, :, j + 1);
            dX(:, j) = mf(:, j) + C*(dX(:, j + 1) - mp(:, j + 1));
        end
    end
end
