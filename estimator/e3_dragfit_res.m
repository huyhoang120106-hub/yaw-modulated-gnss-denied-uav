function [r, J] = e3_dragfit_res(th, U, RB, A, blk, K, form, sw, use, sa, ep)
%E3_DRAGFIT_RES Residuals of the whole-series drag fit in 3D (E3_DRAGFIT_SM) and, if asked, the analytic Jacobian (J-C1).
%   [r, J] = E3_DRAGFIT_RES(th, U, RB, A, blk, K, form, sw, use, sa, ep): th = [log c; b; wind per block], U 3 x n,
%   RB 3 x 3 x n (R_hat at each fix). Accelerometer residuals (unscaled by sw; weighted by sa) then the wind changes
%   scaled by sw. Body x, y airspeed v = R_hat(1:2, 1:2)' (u(1:2) - w) + R_hat(3, 1:2)' u(3), d v / d w = -R_hat(1:2, 1:2)'.
n = numel(blk);
nc = 2*(1 + (form == 'M'));
cc = reshape(exp(th(1:nc)), 2, []);
b = th(nc + (1:2));
w = reshape(th(nc + 3:end), 2, K);
u = U(1:2, :) - w(:, blk);
a11 = reshape(RB(1, 1, :), 1, n);   % R_hat(1:2, 1:2)' = [a11 a21; a12 a22]
a21 = reshape(RB(2, 1, :), 1, n);
a12 = reshape(RB(1, 2, :), 1, n);
a22 = reshape(RB(2, 2, :), 1, n);
v = [a11.*u(1, :) + a21.*u(2, :) + reshape(RB(3, 1, :), 1, n).*U(3, :); ...
     a12.*u(1, :) + a22.*u(2, :) + reshape(RB(3, 2, :), 1, n).*U(3, :)];
a13 = reshape(RB(1, 3, :), 1, n);   % body z airspeed vz = R_hat(1:2, 3)' (u(1:2) - w) + R_hat(3, 3) u(3)
a23 = reshape(RB(2, 3, :), 1, n);
vz = a13.*u(1, :) + a23.*u(2, :) + reshape(RB(3, 3, :), 1, n).*U(3, :);
s = sqrt(sum(v.^2, 1) + vz.^2) + ep;   % |v| = the 3D body airspeed, as E3X_DRAG; ep: speed floor against 0/0 (g.sm_eps)
switch form
    case 'L'
        pr = -cc(:, 1).*v;
    case 'Q'
        pr = -cc(:, 1).*(s.*v);
    otherwise
        pr = -(cc(:, 1).*v + cc(:, 2).*(s.*v));
end
sa = sa(:).*ones(2, 1);
e = (A - pr - b)./sa;
e(:, ~use) = 0;
dw = diff(w, 1, 2)/sw;
r = [e(:); dw(:)];
if nargout < 2
    return;
end
np = numel(th);
J = zeros(numel(r), np);
for j = 1:n
    if ~use(j)
        continue;
    end
    rows = 2*j - 1:2*j;
    vj = v(:, j);
    sj = s(j);
    vzj = vz(j);
    Rz3 = [a13(j), a23(j)];                 % d vz / d w = -Rz3
    % d pred / d v (2 x 2), per axis i: pred_i = -(c1 v_i + c2 s v_i)
    for i = 1:2
        switch form
            case 'L'
                dpdw3 = zeros(1, 2);
                dpdv = -cc(i, 1)*[i == 1, i == 2];
                J(rows(i), i) = cc(i, 1)*vj(i)/sa(i);   % d e / d log c = -d pred / d log c = c v_i
            case 'Q'
                dpdv = -cc(i, 1)*(sj*[i == 1, i == 2] + vj(i)*vj.'/sj);
                J(rows(i), i) = cc(i, 1)*sj*vj(i)/sa(i);
                dpdw3 = cc(i, 1)*vj(i)*vzj/sj*Rz3;   % d pred_i / d w through vz
            otherwise
                dpdv = -cc(i, 1)*[i == 1, i == 2] - cc(i, 2)*(sj*[i == 1, i == 2] + vj(i)*vj.'/sj);
                J(rows(i), i) = cc(i, 1)*vj(i)/sa(i);
                J(rows(i), 2 + i) = cc(i, 2)*sj*vj(i)/sa(i);
                dpdw3 = cc(i, 2)*vj(i)*vzj/sj*Rz3;
        end
        J(rows(i), nc + i) = -1/sa(i);   % d e / d b_i
        Rt = [a11(j), a21(j); a12(j), a22(j)];   % v = Rt (u - w) + v0
        kw = nc + 2 + 2*blk(j) - 1;
        J(rows(i), kw:kw + 1) = (dpdv*Rt - dpdw3)/sa(i);   % d e / d w = -d pred/d w = dpdv * Rt - (d pred / d w through vz)
    end
end
m = numel(e);
for k = 1:K - 1
    rw = m + (2*k - 1:2*k);
    kw = nc + 2 + 2*k - 1;
    J(rw, kw:kw + 1) = -eye(2)/sw;
    J(rw, kw + 2:kw + 3) = eye(2)/sw;
end
end
