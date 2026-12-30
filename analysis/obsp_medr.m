function m = obsp_medr(P)
%OBSP_MEDR Median of |e| for a mixture of zero-mean 2-D Gaussians with equal weights.
%   m = OBSP_MEDR(P), P (2 x 2 x n) covariances. Exact per component:
%     Pr(|e| <= r) = (1 / 2 pi) int_0^2pi [1 - exp(-r^2 / (2 g(phi)))] dphi,
%     g(phi) = l1 cos^2 phi + l2 sin^2 phi (l1, l2 the eigenvalues);
%   the mixture probability is the mean over components; the median is found by bisection.
nphi = 720;                         % NUMERIC: quadrature points on [0, 2 pi) (periodic, spectral accuracy)
tol = 1e-6;                         % NUMERIC: relative bisection tolerance
phi = (0:nphi - 1)*2*pi/nphi;
n = size(P, 3);
G = zeros(n, nphi);
for i = 1:n
    l = eig(0.5*(P(:, :, i) + P(:, :, i).'));
    l = max(l, 0);
    G(i, :) = l(1)*cos(phi).^2 + l(2)*sin(phi).^2;
end
G = max(G, realmin);
cdf = @(r) mean(mean(1 - exp(-r^2./(2*G)), 2));
hi = sqrt(max(G(:)))*10 + eps;
lo = 0;
while (hi - lo) > tol*hi
    mid = 0.5*(lo + hi);
    if cdf(mid) < 0.5
        lo = mid;
    else
        hi = mid;
    end
end
m = 0.5*(lo + hi);
end
